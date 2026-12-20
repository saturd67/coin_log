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
