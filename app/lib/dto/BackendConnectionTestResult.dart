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
