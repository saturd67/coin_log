import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Creates the HTTP clients used to talk to the backend. They accept only the
/// backend's own certificate, a copy of which is included in the app.
class BackendHttpClientService {
  /// Copy of the backend's server.crt. Replace it and rebuild the app when the
  /// backend gets a new certificate. Never add server.key to the app.
  static const String serverCertificateAssetPath = "assets/server.crt";

  static final BackendHttpClientService _instance = BackendHttpClientService._internal();

  factory BackendHttpClientService() => _instance;

  BackendHttpClientService._internal();

  Uint8List? _serverCertificateDer;

  /// Returns a new client; the caller must close it.
  Future<http.Client> create() async {
    final serverCertificateDer = _serverCertificateDer ??= _decodePem(await rootBundle.loadString(serverCertificateAssetPath));

    // No certificate is trusted up front, so each one is checked by the callback.
    // It ignores the host, because the backend has no fixed IP address, and the
    // expiry date: only the exact certificate in the app is accepted.
    final httpClient = HttpClient(context: SecurityContext(withTrustedRoots: false))
      ..badCertificateCallback = (x509Certificate, host, port) => listEquals(x509Certificate.der, serverCertificateDer);
    return IOClient(httpClient);
  }

  static Uint8List _decodePem(String pem) {
    final base64Certificate = pem.replaceAll(RegExp(r"-----(BEGIN|END) CERTIFICATE-----|\s"), "");
    return base64Decode(base64Certificate);
  }
}
