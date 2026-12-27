import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import 'startup_mode.dart';

const startupSettingsPageId = 'startup';

RemyaSettingsPage startupSettingsPage(SettingsClient client) =>
    RemyaSettingsPage(
      id: startupSettingsPageId,
      title: l10n.startup,
      icon: Icons.speed_rounded,
      category: .system,
      builder: (_) => _StartupSettings(client: client),
    );

class _StartupSettings extends StatefulWidget {
  const _StartupSettings({required this.client});

  final SettingsClient client;

  @override
  State<_StartupSettings> createState() => _StartupSettingsState();
}

class _StartupSettingsState extends State<_StartupSettings> {
  late final _preferences = AppPreferences(
    launcherPreferencesId,
    client: widget.client,
  );
  StreamSubscription<bool>? _watch;
  bool? _resident;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    unawaited(_watch?.cancel());
    _watch = _preferences
        .watch(residentStartupKey)
        .map(readResidentStartup)
        .listen(
          (resident) => setState(() => _resident = resident),
          onError: (Object _) => setState(() {
            _resident = null;
            _error = l10n.couldNotReadTheStartupPreferenceFrom;
          }),
        );
  }

  void _retry() {
    setState(() => _error = null);
    _listen();
  }

  Future<void> _save(bool resident) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    var saved = false;
    try {
      final value = readResidentStartup(
        await _preferences.set(residentStartupKey, resident),
      );
      saved = true;
      if (mounted) setState(() => _resident = value);
      if (value) {
        final result = await Process.run('systemctl', [
          '--user',
          'start',
          'top.remya.launcher.gui.service',
        ]);
        if (result.exitCode != 0) throw StateError('Could not start Launcher.');
      }
    } on Object {
      if (mounted) {
        setState(
          () => _error = saved
              ? l10n.fastStartupWasSavedLauncherCouldNot
              : l10n.couldNotSaveTheStartupPreference,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    unawaited(_watch?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      if (_resident == null && _error == null) const RemyaLoadingBar(),
      if (_error case final message?)
        SettingsErrorCard(
          message: message,
          onRetry: _resident == null ? _retry : null,
        ),
      SettingsSurface(
        padding: .zero,
        child: SettingRow(
          id: residentStartupKey,
          label: SettingLabel(
            l10n.startupMode,
            description: l10n.onDemandExitsWhenClosedFastStartup,
          ),
          control: SettingsSegmentedButton<bool>(
            segments: [
              SettingsSegment(false, l10n.onDemand),
              SettingsSegment(true, l10n.fastStartup),
            ],
            selected: _resident,
            onSelected: _resident == null || _saving ? null : _save,
          ),
        ),
      ),
    ],
  );
}
