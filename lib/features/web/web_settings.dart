import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import 'web_client.dart';

RemyaSettingsPage webSettingsPage(WebClient client) => RemyaSettingsPage(
  id: 'web',
  title: l10n.web,
  icon: Icons.public_rounded,
  category: .system,
  builder: (_) => _WebSettings(client: client),
);

class _WebSettings extends StatefulWidget {
  const _WebSettings({required this.client});

  final WebClient client;

  @override
  State<_WebSettings> createState() => _WebSettingsState();
}

class _WebSettingsState extends State<_WebSettings> {
  WebSyncStatus? _status;
  String? _error;
  WebPrefs? _prefs;
  Timer? _poll;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_update());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _update({
    Future<void> Function()? action,
    String? failure,
  }) async {
    if (_busy) return;
    _poll?.cancel();
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    if (action != null) {
      try {
        await action();
      } on Object {
        error = failure;
      }
    }
    if (!mounted) return;
    WebSyncStatus? status;
    try {
      status = await widget.client.syncStatus();
    } on Object {
      error ??= l10n.couldNotLoadBrowserProfiles;
    }
    var prefs = _prefs;
    if (prefs == null && status != null) {
      try {
        prefs = await widget.client.prefs();
      } on Object {
        error ??= l10n.couldNotLoadWebPreferences;
      }
    }
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _status = status;
      _error = error;
      _busy = false;
    });
    if (status?.syncing == true && error == null) {
      _poll = Timer(const Duration(seconds: 1), () => unawaited(_update()));
    }
  }

  Future<void> _confirmClear() => _update(
    failure: l10n.couldNotClearLauncherWebData,
    action: () async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.clearLauncherWebData),
          content: Text(l10n.thisTurnsOffAllBrowserProfilesAnd),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: destructiveFilledButtonStyle(context),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.clearData),
            ),
          ],
        ),
      );
      if (mounted && confirmed == true) await widget.client.clear();
    },
  );

  Widget _profileRow(BuildContext context, WebProfile profile) {
    final label = '${profile.browserLabel} · ${profile.label}';
    final status = switch ((profile.errorCode ?? profile.status)
        .toUpperCase()) {
      'SOURCE_LOCKED' || 'LOCKED' => l10n.browserDataIsTemporarilyLocked,
      'PROFILE_PERMISSION_DENIED' ||
      'PERMISSION_DENIED' => l10n.browserDataIsInaccessible,
      'UNSUPPORTED_SCHEMA' => l10n.browserDataFormatIsUnsupported,
      'MISSING' ||
      'PROFILE_MISSING' ||
      'PROFILE_NOT_FOUND' => l10n.profileNotFound,
      'SYNC_FAILED' || 'ERROR' => l10n.couldNotSyncThisProfile,
      _ when !profile.enabled => l10n.off,
      'SYNCING' || 'PENDING' || 'QUEUED' => l10n.syncing,
      _ when profile.lastGoodSyncMs != null => l10n.indexed,
      _ => l10n.waitingForFirstSync,
    };
    final lastSync = profile.lastGoodSyncMs;
    final localizations = MaterialLocalizations.of(context);
    final date = lastSync == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(lastSync);
    return SettingRow(
      key: ValueKey(profile.profileId),
      id: profile.profileId,
      label: SettingLabel(
        label,
        description: date == null || !profile.enabled
            ? status
            : l10n.lastSynced(
                status: status,
                date: localizations.formatShortDate(date),
                time: localizations.formatTimeOfDay(
                  TimeOfDay.fromDateTime(date),
                ),
              ),
      ),
      control: Semantics(
        label: l10n.searchBrowserProfile(
          browser: profile.browserLabel,
          profile: profile.label,
        ),
        child: Switch(
          value: profile.enabled,
          onChanged: _busy
              ? null
              : (enabled) => _update(
                  action: () => widget.client.setProfileEnabled(
                    profile.profileId,
                    enabled,
                  ),
                  failure: l10n.couldNotUpdateTheBrowserProfile,
                ),
        ),
      ),
    );
  }

  void _setPrefs(String failure, {String? defaultEngine, String? openTarget}) =>
      unawaited(
        _update(
          action: () async {
            final prefs = await widget.client.setPrefs(
              defaultEngine: defaultEngine,
              openTarget: openTarget,
            );
            if (mounted) _prefs = prefs;
          },
          failure: failure,
        ),
      );

  Widget _searchSettings(WebPrefs prefs) => SettingsGroup(
    title: l10n.search,
    children: [
      SettingRow(
        id: 'default-engine',
        label: SettingLabel(
          l10n.defaultSearchEngine,
          description: l10n.usedByCtrlEnterAndTheFirst,
        ),
        control: SettingsChoice<String>(
          label: l10n.defaultSearchEngine,
          selected: prefs.defaultEngine,
          choices: const {'duckduckgo': 'DuckDuckGo', 'google': 'Google'},
          onSelected: _busy
              ? null
              : (engine) => _setPrefs(
                  l10n.couldNotChangeTheDefaultSearchEngine,
                  defaultEngine: engine,
                ),
        ),
      ),
      SettingRow(
        id: 'open-target',
        label: SettingLabel(
          l10n.openWebPagesIn,
          description: l10n.currentWorkspaceReusesABrowserWindowOn,
        ),
        control: SettingsChoice<String>(
          label: l10n.openWebPagesIn,
          selected: prefs.openTarget,
          choices: {
            'current_workspace': l10n.currentWorkspace,
            'browser_window': l10n.browserWindow,
          },
          onSelected: _busy
              ? null
              : (target) => _setPrefs(
                  l10n.couldNotChangeWhereWebPagesOpen,
                  openTarget: target,
                ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(l10n.turnOnABrowserProfileToSearch),
        if (_error case final error?)
          Padding(
            padding: const .only(top: 12),
            child: SettingsErrorCard(
              message: error,
              onRetry: _busy ? null : _update,
            ),
          ),
        if (_busy && status == null) const RemyaLoadingBar(),
        if (_prefs case final prefs?) _searchSettings(prefs),
        if (status != null) ...[
          SettingsGroup(
            title: l10n.browserProfiles,
            trailing: TextButton.icon(
              onPressed: _busy || status.syncing
                  ? null
                  : () => _update(
                      action: () => widget.client.requestSync(full: true),
                      failure: l10n.couldNotStartBrowserSync,
                    ),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(status.syncing ? l10n.syncing : l10n.refresh),
            ),
            children: [
              if (status.profiles.isEmpty)
                Padding(
                  padding: const .all(20),
                  child: Text(l10n.noSupportedBrowserProfilesFound),
                ),
              for (final profile in status.profiles)
                _profileRow(context, profile),
            ],
          ),
          SettingsGroup(
            title: l10n.localWebData,
            children: [
              SettingRow(
                id: 'clear-web-data',
                label: SettingLabel(
                  l10n.clearWebData,
                  description: l10n.removeTheWebIndexAndSavedWeb,
                ),
                control: SettingsButton(
                  variant: .destructive,
                  onPressed: _busy ? null : _confirmClear,
                  label: l10n.clear2,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
