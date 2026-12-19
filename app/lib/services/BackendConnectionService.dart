/// Address and API key the app uses to talk to the image-processing backend.
class BackendConnection {
  /// Base URL of the backend, e.g. http://coin-log-reader.local:8000.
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
  unreachable(name: "Server not reachable");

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
  String ipAddress;
  String? version;

  DiscoveredBackend({
    required this.instanceName,
    required this.serverUrl,
    required this.ipAddress,
    this.version,
  });
}

/// Stores the backend connection settings and checks that the backend can be reached.
///
/// Prototype: settings are in memory (lost on restart), and testing and
/// discovery return mock results.
///
/// TODO: persist the settings (the API key in secure storage), test by calling
/// GET {serverUrl}/api/connection/test with the X-API-Key header (200 = connected and
/// returns app_version, 401 = key rejected, no response = unreachable), and
/// discover with mDNS.
class BackendConnectionService {
  static const String defaultServerUrl = "http://coin-log-reader.local:8000";

  static final BackendConnectionService _instance = BackendConnectionService._internal();

  factory BackendConnectionService() => _instance;

  BackendConnectionService._internal();

  BackendConnection _backendConnection = BackendConnection();

  Future<BackendConnection> find() async => _backendConnection.copy();

  Future<void> save(BackendConnection backendConnection) async {
    _backendConnection = backendConnection.copy();
  }

  /// Mock: an address without http(s):// is unreachable, an empty key or a
  /// "change-me" key from .env.example is rejected, anything else connects.
  Future<BackendConnectionTestResult> testConnection(BackendConnection backendConnection) async {
    await Future.delayed(const Duration(milliseconds: 1200));

    final serverUri = Uri.tryParse(backendConnection.serverUrl.trim());
    final isValidServerUri = serverUri != null && (serverUri.scheme == "http" || serverUri.scheme == "https") && serverUri.host.isNotEmpty;
    if (!isValidServerUri) {
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.unreachable,
        message: "Could not reach ${backendConnection.serverUrl}. Check the address, and that the phone and server are on the same Wi-Fi.",
        testedAt: DateTime.now(),
      );
    }

    final apiKey = backendConnection.apiKey.trim();
    if (apiKey.isEmpty || apiKey.startsWith("change-me")) {
      return BackendConnectionTestResult(
        status: BackendConnectionStatus.unauthorized,
        message: "The server rejected the API key (401). Use one of the keys in the backend's API_KEYS.",
        responseTime: const Duration(milliseconds: 84),
        testedAt: DateTime.now(),
      );
    }

    return BackendConnectionTestResult(
      status: BackendConnectionStatus.success,
      message: "The server accepted the API key.",
      serverVersion: "0.1.0",
      responseTime: const Duration(milliseconds: 84),
      testedAt: DateTime.now(),
    );
  }

  /// Mock: always finds one server.
  Future<List<DiscoveredBackend>> discover() async {
    await Future.delayed(const Duration(seconds: 2));

    return [
      DiscoveredBackend(
        instanceName: "Coin Log Reader",
        serverUrl: defaultServerUrl,
        ipAddress: "192.168.1.20",
        version: "0.1.0",
      ),
    ];
  }
}
