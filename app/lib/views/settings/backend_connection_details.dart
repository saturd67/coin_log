import 'dart:async';

import 'package:coin_log/main.dart';
import 'package:coin_log/dto/BackendConnection.dart';
import 'package:coin_log/dto/BackendConnectionTestResult.dart';
import 'package:coin_log/dto/DiscoveredBackend.dart';
import 'package:coin_log/services/BackendConnectionService.dart';
import 'package:coin_log/shared_widgets/themed_toast.dart';
import 'package:coin_log/utils/DateTimeFormatter.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

import '../base_view.dart';

/// Settings for the image-processing backend: its address, the API key the app
/// sends, and a button to test that the two can talk.
class BackendConnectionDetails extends StatefulWidget implements BaseView {
  static const classNameValue = 'BackendConnectionDetails';

  @override
  String get className => classNameValue;

  const BackendConnectionDetails({super.key});

  @override
  State<BackendConnectionDetails> createState() => _BackendConnectionDetailsState();
}

class _BackendConnectionDetailsState extends State<BackendConnectionDetails> {
  final _log = Logger('BackendConnectionDetails');

  final BackendConnectionService _backendConnectionService = BackendConnectionService();

  final TextEditingController _serverUrlController = TextEditingController();
  final TextEditingController _apiKeyController = TextEditingController();

  bool _isApiKeyVisible = false;
  bool _isTesting = false;
  BackendConnectionTestResult? _backendConnectionTestResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final backendConnection = await _backendConnectionService.find();
    if (!mounted) return;
    setState(() {
      _serverUrlController.text = backendConnection.serverUrl;
      _apiKeyController.text = backendConnection.apiKey;
    });
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  BackendConnection get _formBackendConnection => BackendConnection(
        serverUrl: _serverUrlController.text.trim(),
        apiKey: _apiKeyController.text.trim(),
      );

  /// An earlier test result no longer applies once the address or key changes.
  void _clearTestResult() {
    if (_backendConnectionTestResult == null) return;
    setState(() {
      _backendConnectionTestResult = null;
    });
  }

  Future<void> _save() async {
    final backendConnection = _formBackendConnection;
    final serverUrl = BackendConnectionService.normalizeServerUrl(backendConnection.serverUrl);
    if (serverUrl == null) {
      ThemedToast.showToast("Enter a valid server address, e.g. ${BackendConnection.defaultServerUrl}.");
      return;
    }
    backendConnection.serverUrl = serverUrl;

    try {
      await _backendConnectionService.save(backendConnection);
    } catch (e) {
      _log.severe("Failed to save the backend connection", e);
      ThemedToast.showToast("Failed to save the backend connection.");
      return;
    }
    if (!mounted) return;
    ThemedToast.showToast("Backend connection saved.");
    Navigator.of(context).pop();
  }

  Future<void> _testConnection() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isTesting = true;
      _backendConnectionTestResult = null;
    });

    final backendConnectionTestResult = await _backendConnectionService.testConnection(_formBackendConnection);
    if (!mounted) return;

    setState(() {
      _isTesting = false;
      _backendConnectionTestResult = backendConnectionTestResult;
    });
  }

  Future<void> _findServersOnWifi() async {
    FocusScope.of(context).unfocus();

    final discoveredBackend = await showModalBottomSheet<DiscoveredBackend>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.secondary,
      builder: (context) => _DiscoverBackendSheet(backendConnectionService: _backendConnectionService),
    );

    if (discoveredBackend == null) return;

    _serverUrlController.text = discoveredBackend.serverUrl;
    _clearTestResult();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          shadowColor: colorScheme.surface,
          backgroundColor: colorScheme.primary,
          title: const Text("Backend Connection"),
          actions: [
            IconButton(onPressed: _save, icon: const Icon(Icons.check_box)),
          ],
        ),
        body: Container(
          color: colorScheme.secondary,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: colorScheme.onTertiary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      "Image import sends your images to the Coin Log Reader server to read the transactions. The phone and the server must be on the same Wi-Fi.",
                      style: TextStyle(fontSize: 13, color: colorScheme.onTertiary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const _FieldLabel(text: "Server address"),
              _ConnectionTextField(
                controller: _serverUrlController,
                hintText: BackendConnection.defaultServerUrl,
                textInputType: TextInputType.url,
                onChanged: (_) => _clearTestResult(),
                suffixIcon: IconButton(
                  tooltip: "Find on Wi-Fi",
                  icon: Icon(Icons.wifi_find, color: colorScheme.primary),
                  onPressed: _findServersOnWifi,
                ),
              ),
              _FieldHelper(text: "Tap the Wi-Fi icon to find the server, or enter its address."),
              const SizedBox(height: 14),
              const _FieldLabel(text: "API key"),
              _ConnectionTextField(
                controller: _apiKeyController,
                hintText: "Paste the API key",
                isObscured: !_isApiKeyVisible,
                onChanged: (_) => _clearTestResult(),
                suffixIcon: IconButton(
                  tooltip: _isApiKeyVisible ? "Hide" : "Show",
                  icon: Icon(_isApiKeyVisible ? Icons.visibility_off : Icons.visibility, color: colorScheme.primary),
                  onPressed: () {
                    setState(() {
                      _isApiKeyVisible = !_isApiKeyVisible;
                    });
                  },
                ),
              ),
              _FieldHelper(text: "One of the keys in API_KEYS in the server's .env file."),
              const SizedBox(height: 20),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colorScheme.primary,
                    side: BorderSide(color: colorScheme.primary),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  onPressed: _isTesting ? null : _testConnection,
                  icon: _isTesting
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: colorScheme.primary))
                      : const Icon(Icons.network_check, size: 20),
                  label: Text(_isTesting ? "Testing..." : "Test connection"),
                ),
              ),
              if (_backendConnectionTestResult != null) ...[
                const SizedBox(height: 12),
                _TestResultCard(backendConnectionTestResult: _backendConnectionTestResult!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.displayMedium),
    );
  }
}

class _FieldHelper extends StatelessWidget {
  final String text;

  const _FieldHelper({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 2),
      child: Text(text, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onTertiary)),
    );
  }
}

/// Text field styled like [ThemedTextField], with a suffix icon and optional obscuring.
class _ConnectionTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final TextInputType? textInputType;
  final bool isObscured;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;

  const _ConnectionTextField({
    required this.controller,
    required this.hintText,
    this.textInputType,
    this.isObscured = false,
    this.suffixIcon,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return TextField(
      controller: controller,
      style: Theme.of(context).textTheme.bodyMedium,
      keyboardType: textInputType,
      obscureText: isObscured,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        isDense: true,
        suffixIcon: suffixIcon,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.0),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.0),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
    );
  }
}

class _TestResultCard extends StatelessWidget {
  final BackendConnectionTestResult backendConnectionTestResult;

  const _TestResultCard({required this.backendConnectionTestResult});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusColor = backendConnectionTestResult.isSuccess ? colorScheme.success : colorScheme.danger;
    final statusIconData = switch (backendConnectionTestResult.status) {
      BackendConnectionStatus.success => Icons.check_circle,
      BackendConnectionStatus.unauthorized => Icons.key_off,
      BackendConnectionStatus.unreachable => Icons.wifi_off,
      BackendConnectionStatus.failed => Icons.error_outline,
    };
    final details = [
      if (backendConnectionTestResult.serverVersion != null) "Version ${backendConnectionTestResult.serverVersion}",
      if (backendConnectionTestResult.responseTime != null) "${backendConnectionTestResult.responseTime!.inMilliseconds} ms",
      "Tested ${DateTimeFormatter.toTime(backendConnectionTestResult.testedAt)}",
    ].join(" · ");

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.08),
        border: Border.all(color: statusColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(statusIconData, color: statusColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  backendConnectionTestResult.status.name,
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(backendConnectionTestResult.message, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text(details, style: TextStyle(fontSize: 12, color: colorScheme.onTertiary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet that searches the Wi-Fi for servers and returns the one tapped.
class _DiscoverBackendSheet extends StatefulWidget {
  final BackendConnectionService backendConnectionService;

  const _DiscoverBackendSheet({required this.backendConnectionService});

  @override
  State<_DiscoverBackendSheet> createState() => _DiscoverBackendSheetState();
}

class _DiscoverBackendSheetState extends State<_DiscoverBackendSheet> {
  bool _isSearching = true;
  bool _isSearchFailed = false;
  final List<DiscoveredBackend> _discoveredBackends = [];
  StreamSubscription<DiscoveredBackend>? _discoveredBackendSubscription;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    // Stops the Wi-Fi search if the sheet is closed before it ends.
    _discoveredBackendSubscription?.cancel();
    super.dispose();
  }

  void _search() {
    _discoveredBackendSubscription?.cancel();
    setState(() {
      _isSearching = true;
      _isSearchFailed = false;
      _discoveredBackends.clear();
    });

    _discoveredBackendSubscription = widget.backendConnectionService.discover().listen(
      (discoveredBackend) {
        if (!mounted) return;
        setState(() {
          // The same server can be reported more than once (found, resolved, updated).
          _discoveredBackends.removeWhere((existingDiscoveredBackend) => existingDiscoveredBackend.instanceName == discoveredBackend.instanceName);
          _discoveredBackends.add(discoveredBackend);
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _isSearchFailed = true;
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() {
          _isSearching = false;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text("Servers on this Wi-Fi", style: Theme.of(context).textTheme.displayMedium),
              trailing: _isSearching
                  ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: colorScheme.primary))
                  : IconButton(icon: Icon(Icons.refresh, color: colorScheme.primary), onPressed: _search),
            ),
            const Divider(height: 1),
            if (_discoveredBackends.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _isSearchFailed
                      ? "Could not search the Wi-Fi. Check that Wi-Fi is on and that Coin Log may access the local network."
                      : _isSearching
                          ? "Searching..."
                          : "No server found. Check that the server is running and on the same Wi-Fi.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.onTertiary),
                ),
              )
            else
              for (final discoveredBackend in _discoveredBackends)
                ListTile(
                  leading: Icon(Icons.dns_outlined, color: colorScheme.primary),
                  title: Text(discoveredBackend.instanceName, style: Theme.of(context).textTheme.bodyMedium),
                  subtitle: Text(
                    [
                      discoveredBackend.serverUrl,
                      if (discoveredBackend.hostname != null) discoveredBackend.hostname!,
                      if (discoveredBackend.version != null) "v${discoveredBackend.version}",
                    ].join(" · "),
                    style: TextStyle(fontSize: 12, color: colorScheme.onTertiary),
                  ),
                  onTap: () => Navigator.of(context).pop(discoveredBackend),
                ),
          ],
        ),
      ),
    );
  }
}
