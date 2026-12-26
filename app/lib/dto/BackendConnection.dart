/// Address and API key the app uses to talk to the image-processing backend.
class BackendConnection {
  /// The name the backend announces on the Wi-Fi (MDNS_HOSTNAME) and its default port.
  static const String defaultServerUrl = "https://coin-log-reader.local:8000";

  /// Base URL of the backend, e.g. https://192.168.1.20:8000 (without the /api prefix).
  String serverUrl;

  /// Sent as the X-API-Key header. One key per phone, set in the backend's .env (API_KEYS).
  String apiKey;

  BackendConnection({
    this.serverUrl = defaultServerUrl,
    this.apiKey = "",
  });

  BackendConnection copy() => BackendConnection(serverUrl: serverUrl, apiKey: apiKey);
}
