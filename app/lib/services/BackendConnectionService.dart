import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

/// Address and API key the app uses to talk to the image-processing backend.
class BackendConnection {
  /// Base URL of the backend, e.g. http://192.168.1.20:8000 (without the /api prefix).
  String serverUrl;

  /// Sent as the X-API-Key header. One key per phone, set in the backend's .env (API_KEYS).
  String apiKey;

  BackendConnection({
    this.serverUrl = BackendConnectionService.defaultServerUrl,
    this.apiKey = "",
  });

  BackendConnection copy() => BackendConnection(serverUrl: serverUrl, apiKey: apiKey);
}

enum BackendConnectionStatus {
  success(name: "Connected"),
  unauthorized(name: "API key rejected"),
  unreachable(name: "Server not reachable"),
  failed(name: "Connection failed");

  final String name;

  const BackendConnectionStatus({required this.name});
}

class BackendConnectionTestResult {
  BackendConnectionStatus status;
  String message;
  String? serverVersion;
  Duration? responseTime;
  DateTime testedAt;

  BackendConnectionTestResult({
    required this.status,
    required this.message,
    this.serverVersion,
    this.responseTime,
    required this.testedAt,
  });

  bool get isSuccess => status == BackendConnectionStatus.success;
}

/// A backend found on the local Wi-Fi through mDNS (service type _coinlog._tcp).
class DiscoveredBackend {
  String instanceName;
  String serverUrl;

  /// mDNS hostname, e.g. coin-log-reader.local. Null when the platform does not report it.
  String? hostname;
  String? version;

  DiscoveredBackend({
    required this.instanceName,
    required this.serverUrl,
    this.hostname,
    this.version,
  });
}

/// Stores the backend connection settings, checks that the backend can be
/// reached with them, and finds backends on the local Wi-Fi.
class BackendConnectionService {
  static const String defaultServerUrl = "http://coin-log-reader.local:8000";

  /// Must match API_PREFIX in the backend's .env.
  static const String apiPathPrefix = "/api";

  /// Must match SERVICE_TYPE in the backend's mdns_advertiser.py.
  static const String mdnsServiceType = "_coinlog._tcp";

  static const String _serverUrlStorageKey = "backend_connection.server_url";
  static const String _apiKeyStorageKey = "backend_connection.api_key";
  static const Duration _connectionTestTimeout = Duration(seconds: 5);
  static const Duration _discoverySearchDuration = Duration(seconds: 5);

  static final BackendConnectionService _instance = BackendConnectionService._internal();

  factory BackendConnectionService() => _instance;

  BackendConnectionService._internal();

  final _log = Logger('BackendConnectionService');

  // Keychain on iOS, encrypted storage on Android. Keeps the API key out of the
  // SQLite database, so it is not included in data exports.
  final FlutterSecureStorage _flutterSecureStorage = const FlutterSecureStorage();

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  Future<BackendConnection> find() async {
    try {
      final serverUrl = await _flutterSecureStorage.read(key: _serverUrlStorageKey);
      final apiKey = await _flutterSecureStorage.read(key: _apiKeyStorageKey);
      return BackendConnection(
        serverUrl: serverUrl ?? defaultServerUrl,
        apiKey: apiKey ?? "",
      );
    } catch (e) {
      _log.severe("Failed to read the backend connection settings", e);
      return BackendConnection();
    }
  }

  /// Saves [backendConnection] with its server URL normalised by [normalizeServerUrl].
  /// Throws [FormatException] if the server URL is not valid.
  Future<void> save(BackendConnection backendConnection) async {
    final serverUrl = normalizeServerUrl(backendConnection.serverUrl);
    if (serverUrl == null) {
      throw FormatException("Invalid server address", backendConnection.serverUrl);
    }

    await _flutterSecureStorage.write(key: _serverUrlStorageKey, value: serverUrl);
    await _flutterSecureStorage.write(key: _apiKeyStorageKey, value: backendConnection.apiKey.trim());
    _log.info("Saved backend connection to $serverUrl");
  }

  /// Returns [serverUrl] as http(s)://host[:port][/path] without a trailing
  /// slash or /api prefix, or null if it is not a valid address. Adds http://
  /// when no scheme is given, so "192.168.1.20:8000" is accepted.
  static String? normalizeServerUrl(String serverUrl) {
    var value = serverUrl.trim();
    if (value.isEmpty) return null;
    if (!value.contains("://")) value = "http://$value";

    final serverUri = Uri.tryParse(value);
    if (serverUri == null || !(serverUri.scheme == "http" || serverUri.scheme == "https") || serverUri.host.isEmpty) {
      return null;
    }

    var path = serverUri.path.replaceAll(RegExp(r"/+$"), "");
    if (path.endsWith(apiPathPrefix)) path = path.substring(0, path.length - apiPathPrefix.length);

    return Uri(
      scheme: serverUri.scheme,
      host: serverUri.host,
      port: serverUri.hasPort ? serverUri.port : null,
      path: path,
    ).toString();
  }

  /// Full URL of a backend endpoint, e.g. apiUri(serverUrl, "/connection/test").
  static Uri? apiUri(String serverUrl, String endpointPath) {
    final normalizedServerUrl = normalizeServerUrl(serverUrl);
    if (normalizedServerUrl == null) return null;
    return Uri.parse("$normalizedServerUrl$apiPathPrefix$endpointPath");
  }

  // ---------------------------------------------------------------------------
  // Connection test
  // ---------------------------------------------------------------------------

  /// Calls GET /api/connection/test with the API key. The endpoint is behind the
  /// backend's API key check, so a 200 means both the address and the key work.
  Future<BackendConnectionTestResult> testConnection(BackendConnection backendConnection) async {
    final connectionTestUri = apiUri(backendConnection.serverUrl, "/connection/test");
    if (connectionTestUri == null) {
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.unreachable,
        message: "Enter a valid server address, e.g. $defaultServerUrl.",
        testedAt: DateTime.now(),
      );
    }

    final apiKey = backendConnection.apiKey.trim();
    final serverAddress = "${connectionTestUri.host}:${connectionTestUri.port}";
    final httpClient = http.Client();
    final stopwatch = Stopwatch()..start();

    try {
      final response = await httpClient.get(connectionTestUri, headers: {"X-API-Key": apiKey}).timeout(_connectionTestTimeout);
      stopwatch.stop();
      _log.info("Connection test to $connectionTestUri: HTTP ${response.statusCode}");

      final responseJson = _tryDecodeJson(response.body);

      if (response.statusCode == 200) {
        final appName = responseJson?["app_name"] as String?;
        return BackendConnectionTestResult(
          status: BackendConnectionStatus.success,
          message: "Connected to ${appName ?? serverAddress}. The server accepted the API key.",
          serverVersion: responseJson?["app_version"] as String?,
          responseTime: stopwatch.elapsed,
          testedAt: DateTime.now(),
        );
      }

      if (response.statusCode == 401) {
        return BackendConnectionTestResult(
          status: BackendConnectionStatus.unauthorized,
          message: apiKey.isEmpty
              ? "The server is reachable, but needs an API key. Enter one of the keys in the server's API_KEYS."
              : "The server is reachable, but rejected the API key. Check it against the server's API_KEYS.",
          responseTime: stopwatch.elapsed,
          testedAt: DateTime.now(),
        );
      }

      if (response.statusCode == 404) {
        return BackendConnectionTestResult(
          status: BackendConnectionStatus.failed,
          message: "$serverAddress answered, but has no connection test endpoint (HTTP 404). Check the address, or update the server.",
          responseTime: stopwatch.elapsed,
          testedAt: DateTime.now(),
        );
      }

      final detail = responseJson?["detail"];
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.failed,
        message: "The server answered with HTTP ${response.statusCode}${detail is String ? ": $detail" : "."}",
        responseTime: stopwatch.elapsed,
        testedAt: DateTime.now(),
      );
    } on TimeoutException {
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.unreachable,
        message: "No answer from $serverAddress within ${_connectionTestTimeout.inSeconds} seconds. Check that the server is running and on the same Wi-Fi.",
        testedAt: DateTime.now(),
      );
    } on Exception catch (e) {
      // SocketException, HandshakeException and http.ClientException: no connection at all.
      _log.warning("Connection test to $connectionTestUri failed", e);
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.unreachable,
        message: "Could not connect to $serverAddress. Check the address, and that the phone and server are on the same Wi-Fi.",
        testedAt: DateTime.now(),
      );
    } finally {
      httpClient.close();
    }
  }

  Map<String, dynamic>? _tryDecodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Discovery
  // ---------------------------------------------------------------------------

  /// Searches the Wi-Fi for backends for [searchDuration], emitting each one as
  /// it is found. The stream closes when the search ends; cancelling the
  /// subscription stops the search early.
  Stream<DiscoveredBackend> discover({Duration searchDuration = _discoverySearchDuration}) {
    final streamController = StreamController<DiscoveredBackend>();
    BonsoirDiscovery? bonsoirDiscovery;
    StreamSubscription<BonsoirDiscoveryEvent>? bonsoirDiscoveryEventSubscription;
    Timer? stopTimer;

    void addBonsoirService(BonsoirService bonsoirService) {
      final discoveredBackend = _toDiscoveredBackend(bonsoirService);
      if (discoveredBackend != null && !streamController.isClosed) {
        streamController.add(discoveredBackend);
      }
    }

    Future<void> stop() async {
      stopTimer?.cancel();
      await bonsoirDiscoveryEventSubscription?.cancel();
      try {
        if (bonsoirDiscovery != null && !bonsoirDiscovery!.isStopped) await bonsoirDiscovery!.stop();
      } catch (e) {
        _log.warning("Failed to stop the Wi-Fi search", e);
      }
      if (!streamController.isClosed) unawaited(streamController.close());
    }

    streamController.onListen = () async {
      try {
        bonsoirDiscovery = BonsoirDiscovery(type: mdnsServiceType);
        await bonsoirDiscovery!.initialize();
        bonsoirDiscoveryEventSubscription = bonsoirDiscovery!.eventStream!.listen((bonsoirDiscoveryEvent) {
          switch (bonsoirDiscoveryEvent) {
            case BonsoirDiscoveryServiceFoundEvent():
              // resolve() does nothing (and no resolved event follows) when the
              // service already has its addresses.
              if (bonsoirDiscoveryEvent.service.hostAddresses.isNotEmpty) {
                addBonsoirService(bonsoirDiscoveryEvent.service);
              } else {
                bonsoirDiscoveryEvent.service.resolve(bonsoirDiscovery!.serviceResolver);
              }
            case BonsoirDiscoveryServiceResolvedEvent():
              addBonsoirService(bonsoirDiscoveryEvent.service);
            case BonsoirDiscoveryServiceUpdatedEvent():
              addBonsoirService(bonsoirDiscoveryEvent.service);
            default:
              break;
          }
        });
        await bonsoirDiscovery!.start();
        stopTimer = Timer(searchDuration, stop);
      } catch (e, stackTrace) {
        _log.severe("Failed to search the Wi-Fi for servers", e, stackTrace);
        if (!streamController.isClosed) streamController.addError(e, stackTrace);
        await stop();
      }
    };
    streamController.onCancel = stop;

    return streamController.stream;
  }

  /// Builds the server URL from the service's IP address, because Android
  /// cannot open .local hostnames. Prefers IPv4; IPv6 link-local addresses are
  /// skipped as they need an interface scope.
  DiscoveredBackend? _toDiscoveredBackend(BonsoirService bonsoirService) {
    final internetAddresses = bonsoirService.hostAddresses.map(InternetAddress.tryParse).whereType<InternetAddress>().toList();
    final internetAddress = internetAddresses.where((address) => address.type == InternetAddressType.IPv4).firstOrNull ??
        internetAddresses.where((address) => !address.isLinkLocal).firstOrNull;
    final hostname = bonsoirService.hostname?.replaceAll(RegExp(r"\.$"), "");

    final host = internetAddress?.address ?? hostname;
    if (host == null || host.isEmpty) return null;

    return DiscoveredBackend(
      instanceName: bonsoirService.name,
      serverUrl: Uri(scheme: "http", host: host, port: bonsoirService.port).toString(),
      hostname: hostname,
      version: bonsoirService.attributes["version"],
    );
  }
}
