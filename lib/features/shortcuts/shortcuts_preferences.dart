import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:remya_client/remya_client.dart';

import '../../l10n/l10n.dart';
import '../launcher/startup_mode.dart';
import 'launcher_shortcuts.dart';

const shortcutsSettingsPageId = 'shortcuts';
const launcherShortcutsKey = 'shortcuts';

/// Reads, watches, and persists in-app Launcher shortcuts through Remya Core.
class LauncherShortcutsController extends ChangeNotifier {
  LauncherShortcutsController({SettingsClient? client})
    : _client = client,
      _ownsClient = client == null;

  SettingsClient? _client;
  final bool _ownsClient;
  StreamSubscription<Object?>? _watch;
  StreamSubscription<bool>? _availability;
  LauncherShortcuts _shortcuts = const LauncherShortcuts.defaults();
  bool _loading = true;
  bool _saving = false;
  bool _disposed = false;
  String? _error;

  LauncherShortcuts get shortcuts => _shortcuts;
  bool get loading => _loading;
  bool get saving => _saving;
  String? get error => _error;

  SettingsClient _ensureClient() => _client ??= SettingsClient();

  /// Loads current shortcuts once and keeps listening for live D-Bus changes.
  Future<void> start() async {
    if (_disposed) return;
    final client = _ensureClient();
    _availability ??= client.serviceAvailableChanges.listen((available) {
      if (available && !_disposed) _subscribe();
    }, onError: (Object _) {});
    _subscribe();
    try {
      final raw = await AppPreferences(
        launcherPreferencesId,
        client: client,
      ).get(launcherShortcutsKey);
      if (_disposed) return;
      _shortcuts = LauncherShortcuts.fromJson(raw['value']);
      _loading = false;
      _error = null;
      notifyListeners();
    } on Object {
      if (_disposed) return;
      _loading = false;
      _error = l10n.shortcutLoadError;
      notifyListeners();
    }
  }

  void _subscribe() {
    unawaited(_watch?.cancel());
    final preferences = AppPreferences(
      launcherPreferencesId,
      client: _ensureClient(),
    );
    _watch = preferences
        .watch(launcherShortcutsKey)
        .listen(
          (raw) {
            if (_disposed) return;
            _shortcuts = LauncherShortcuts.fromJson(raw['value']);
            _loading = false;
            _error = null;
            notifyListeners();
          },
          onError: (Object _) {
            if (_disposed) return;
            _loading = false;
            _error = l10n.shortcutLoadError;
            notifyListeners();
          },
        );
  }

  void retry() {
    if (_disposed) return;
    _error = null;
    _loading = true;
    notifyListeners();
    unawaited(start());
  }

  Future<bool> save(LauncherShortcuts next) async {
    if (_disposed) return false;
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      final saved = await AppPreferences(
        launcherPreferencesId,
        client: _ensureClient(),
      ).set(launcherShortcutsKey, next.toJson());
      if (_disposed) return false;
      _shortcuts = LauncherShortcuts.fromJson(saved['value']);
      _loading = false;
      return true;
    } on Object catch (failure) {
      if (!_disposed) {
        _error = l10n.shortcutSaveError(error: '$failure');
      }
      return false;
    } finally {
      if (!_disposed) {
        _saving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_watch?.cancel());
    unawaited(_availability?.cancel());
    if (_ownsClient) unawaited(_client?.close());
    super.dispose();
  }
}
