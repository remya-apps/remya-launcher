import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import '../clipboard/clipboard_policy.dart' show describeError;
import 'files_client.dart';
import 'files_preferences.dart';

part 'files_settings_fields.dart';
part 'files_history_status.dart';

const filesSettingsPageId = 'files';

Map<String, String> get _fileProviderLabels => {
  'memy': 'Memy',
  'xbel': l10n.systemRecentFilesXbel,
};

Map<String, String> get _directoryProviderLabels => {
  'zoxide': 'Zoxide',
  'memy': 'Memy',
  'xbel': l10n.systemRecentFilesXbel,
};

Map<String, String> get _externalWriteModeLabels => {
  'read_only': l10n.readOnly2,
  'launcher': l10n.launcherWrites,
  'delegate_editor': l10n.delegateToEditor,
};

RemyaSettingsPage filesSettingsPage(
  SettingsClient client, {
  FilesClient? files,
}) => RemyaSettingsPage(
  id: filesSettingsPageId,
  title: l10n.files,
  icon: Icons.folder_rounded,
  category: .system,
  children: [
    RemyaSettingsPage(
      id: FilesPreferences.searchId,
      title: l10n.search,
      icon: Icons.search_rounded,
      builder: (_) => _FilesSectionPage(
        key: const ValueKey(FilesPreferences.searchId),
        client: client,
        sectionId: FilesPreferences.searchId,
      ),
    ),
    RemyaSettingsPage(
      id: FilesPreferences.historyId,
      title: l10n.history,
      icon: Icons.history_rounded,
      builder: (_) => _FilesSectionPage(
        key: const ValueKey(FilesPreferences.historyId),
        client: client,
        sectionId: FilesPreferences.historyId,
        files: files,
      ),
    ),
    RemyaSettingsPage(
      id: FilesPreferences.previewId,
      title: l10n.preview,
      icon: Icons.preview_rounded,
      builder: (_) => _FilesSectionPage(
        key: const ValueKey(FilesPreferences.previewId),
        client: client,
        sectionId: FilesPreferences.previewId,
      ),
    ),
    RemyaSettingsPage(
      id: FilesPreferences.actionsId,
      title: l10n.actions,
      icon: Icons.open_in_new_rounded,
      builder: (_) => _FilesSectionPage(
        key: const ValueKey(FilesPreferences.actionsId),
        client: client,
        sectionId: FilesPreferences.actionsId,
      ),
    ),
  ],
);

class _FilesSectionPage extends StatefulWidget {
  const _FilesSectionPage({
    super.key,
    required this.client,
    required this.sectionId,
    this.files,
  });

  final SettingsClient client;
  final String sectionId;
  final FilesClient? files;

  @override
  State<_FilesSectionPage> createState() => _FilesSectionPageState();
}

typedef _ProviderStatus = ({
  String selected,
  String effective,
  String health,
  String reason,
});

typedef _HistoryStatus = ({_ProviderStatus file, _ProviderStatus directory});

class _FilesSectionPageState extends State<_FilesSectionPage> {
  late final FilesPreferences _preferences = FilesPreferences(
    client: widget.client,
  );
  FilesClient? _ownedFiles;
  FilesClient get _filesClient =>
      widget.files ?? (_ownedFiles ??= FilesClient());
  final _subscriptions = <StreamSubscription<Object?>>[];
  Map<String, dynamic>? _value;
  String? _revision;
  int _loadToken = 0;
  bool _loading = true;
  bool _busy = false;
  bool _reloadPending = false;
  String? _readError;
  String? _writeError;
  _HistoryStatus? _historyStatus;
  int _statusToken = 0;
  bool _statusBusy = false;
  String? _statusError;
  bool _clearBusy = false;
  String? _clearError;

  @override
  void initState() {
    super.initState();
    _subscriptions.add(
      widget.client.changes
          .where(
            (change) =>
                change.topic == '${FilesPreferences.appId}.${widget.sectionId}',
          )
          .listen((_) => _reload(), onError: _watchError),
    );
    _subscriptions.add(
      widget.client.serviceAvailableChanges.listen(
        (_) => _reload(),
        onError: _watchError,
      ),
    );
    unawaited(_reload());
  }

  Future<void> _reload() async {
    if (_busy) {
      _reloadPending = true;
      return;
    }
    final token = ++_loadToken;
    setState(() {
      _loading = true;
      _readError = null;
    });
    try {
      final snapshot = await _preferences.readSection(widget.sectionId);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _value = snapshot.value;
        _revision = snapshot.revision;
        _loading = false;
        _readError = null;
        _writeError = null;
      });
      if (widget.sectionId == FilesPreferences.historyId) {
        unawaited(_loadHistoryStatus());
      }
    } on Object catch (error) {
      if (mounted && token == _loadToken) _watchError(error);
    }
  }

  void _watchError(Object error) => setState(() {
    _loadToken++;
    _loading = false;
    _readError = describeError(error);
  });

  Future<void> _save(String key, Object value) async {
    final current = _value;
    final revision = _revision;
    if (_busy ||
        _loading ||
        _readError != null ||
        current == null ||
        revision == null) {
      return;
    }
    final token = ++_loadToken;
    setState(() {
      _busy = true;
      _writeError = null;
    });
    try {
      final updated = await _preferences.replaceSectionValue(
        widget.sectionId,
        key,
        value,
        revision: revision,
        current: current,
      );
      if (!mounted || token != _loadToken) return;
      setState(() {
        _value = updated.value;
        _revision = updated.revision;
        _readError = null;
        _writeError = null;
      });
      if (widget.sectionId == FilesPreferences.historyId) {
        unawaited(_loadHistoryStatus());
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _writeError = describeError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_reloadPending) {
          _reloadPending = false;
          if (_writeError == null) unawaited(_reload());
        }
      }
    }
  }

  bool get _editable =>
      !_busy &&
      !_loading &&
      _readError == null &&
      _value != null &&
      _revision != null;

  Future<void> _editList(_ListField spec, List<String> current) async {
    final next = await showDialog<List<String>>(
      context: context,
      builder: (_) => _LineListDialog(spec: spec, current: current),
    );
    if (!mounted || next == null || _listEquals(next, current)) return;
    await _save(spec.key, next);
  }

  Future<void> _editNumber(_NumberField spec, int current) async {
    final next = await showDialog<int>(
      context: context,
      builder: (_) => _NumberDialog(spec: spec, current: current),
    );
    if (!mounted || next == null || next == current) return;
    await _save(spec.key, next);
  }

  Future<void> _editText(_TextField spec, String current) async {
    final next = await showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(spec: spec, current: current),
    );
    if (!mounted || next == null || next == current) return;
    await _save(spec.key, next);
  }

  SettingRow _toggle(
    String key,
    String title,
    String description,
    bool? value,
  ) => SettingRow(
    id: key,
    label: SettingLabel(title, description: description),
    control: value == null
        ? Text(l10n.unavailable)
        : Semantics(
            label: title,
            child: Switch(
              value: value,
              onChanged: _editable ? (next) => _save(key, next) : null,
            ),
          ),
  );

  SettingRow _dropdown(
    String key,
    String title,
    String description,
    String? value,
    Map<String, String> choices,
  ) => SettingRow(
    id: key,
    label: SettingLabel(title, description: description),
    control: value == null
        ? Text(l10n.unavailable)
        : SettingsDropdown<String>(
            label: title,
            selected: choices.containsKey(value) ? value : null,
            choices: choices,
            onSelected: _editable
                ? (next) => unawaited(_save(key, next))
                : null,
          ),
  );

  SettingRow _listRow(_ListField spec, List<String>? value) => SettingRow(
    id: spec.key,
    label: SettingLabel(spec.title, description: spec.description),
    control: value == null
        ? Text(l10n.unavailable)
        : _ValueButton(
            onPressed: _editable ? () => _editList(spec, value) : null,
            label: spec.summary(value),
          ),
  );

  SettingRow _numberRow(_NumberField spec, int? value) => SettingRow(
    id: spec.key,
    label: SettingLabel(spec.title, description: spec.description),
    control: value == null
        ? Text(l10n.unavailable)
        : SettingsButton(
            onPressed: _editable ? () => _editNumber(spec, value) : null,
            label: spec.format(value),
          ),
  );

  SettingRow _textRow(_TextField spec, String? value) => SettingRow(
    id: spec.key,
    label: SettingLabel(spec.title, description: spec.description),
    control: value == null
        ? Text(l10n.unavailable)
        : _ValueButton(
            onPressed: _editable ? () => _editText(spec, value) : null,
            label: value.isEmpty ? l10n.automatic : value,
          ),
  );

  Future<void> _loadHistoryStatus({bool refresh = false}) async {
    final token = ++_statusToken;
    setState(() {
      _statusBusy = true;
      _statusError = null;
    });
    try {
      final preferences = await _preferences.read();
      final reply = await _filesClient.request(
        refresh ? 'history.refresh' : 'history.status',
        {'preferences': preferences},
      );
      final file = _parseProviderStatus(reply['file']);
      final directory = _parseProviderStatus(reply['directory']);
      if (file == null || directory == null) {
        throw const FormatException(
          'Files service returned an invalid history status.',
        );
      }
      if (!mounted || token != _statusToken) return;
      setState(() {
        _historyStatus = (file: file, directory: directory);
        _statusError = null;
      });
    } on Object catch (error) {
      if (!mounted || token != _statusToken) return;
      setState(() => _statusError = describeError(error));
    } finally {
      if (mounted && token == _statusToken) {
        setState(() => _statusBusy = false);
      }
    }
  }

  Future<void> _clearHistory() async {
    if (_clearBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_rounded),
        title: Text(l10n.clearLauncherHistory),
        content: Text(l10n.thisRemovesRecentFilesAndFoldersRecorded),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.clearHistory),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _clearBusy = true;
      _clearError = null;
    });
    try {
      await _filesClient.request('history.clear', const {'scope': 'launcher'});
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.launcherFilesHistoryCleared)));
      unawaited(_loadHistoryStatus());
    } on Object catch (error) {
      if (mounted) {
        setState(() => _clearError = describeError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _clearBusy = false);
      }
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _ownedFiles?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _value;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if (widget.sectionId == FilesPreferences.historyId)
          Text(l10n.filesHistoryStaysOnThisComputerAnd),
        if (_loading) const RemyaLoadingBar(),
        if (_readError case final error?)
          SettingsErrorCard(
            message: value == null
                ? l10n.remyaCoreCannotProvideFilesPreferences(error: error)
                : l10n.remyaCoreCannotProvideFilesPreferencesShowing(
                    error: error,
                  ),
            onRetry: _busy ? null : _reload,
          ),
        if (_writeError case final error?)
          SettingsErrorCard(
            message: l10n.couldNotSaveFilesPreferences(error: error),
            actionLabel: l10n.reload,
            onRetry: _busy ? null : _reload,
          ),
        ...switch (widget.sectionId) {
          FilesPreferences.searchId => _buildSearch(value),
          FilesPreferences.historyId => _buildHistory(value),
          FilesPreferences.previewId => _buildPreview(value),
          _ => _buildActions(value),
        },
      ],
    );
  }

  List<Widget> _buildSearch(Map<String, dynamic>? value) => [
    SettingsGroup(
      title: l10n.locations,
      children: [
        _listRow(_ListField.roots, _stringList(value, 'roots')),
        _listRow(_ListField.exclusions, _stringList(value, 'exclusions')),
      ],
    ),
    SettingsGroup(
      title: l10n.matchingAndLimits,
      children: [
        _toggle(
          'respect_ignore',
          l10n.respectIgnoreFiles,
          l10n.skipPathsMatchedByGitignoreAndIgnore,
          value?['respect_ignore'] as bool?,
        ),
        _toggle(
          'show_hidden',
          l10n.showHiddenFiles,
          l10n.includeDotfilesAndHiddenDirectoriesInSearch,
          value?['show_hidden'] as bool?,
        ),
        _toggle(
          'contents_enabled',
          l10n.searchFileContents,
          l10n.searchInsideTextFilesInAdditionTo,
          value?['contents_enabled'] as bool?,
        ),
        _numberRow(
          _NumberField.contentsMaxBytes,
          value?['contents_max_bytes'] as int?,
        ),
        _numberRow(_NumberField.resultLimit, value?['result_limit'] as int?),
      ],
    ),
  ];

  List<Widget> _buildHistory(Map<String, dynamic>? value) => [
    SettingsGroup(
      title: l10n.privacyAndSources,
      children: [
        _toggle(
          'enabled',
          l10n.filesHistory,
          l10n.useRecentFilesAndFoldersWhenRanking,
          value?['enabled'] as bool?,
        ),
        _toggle(
          'record_local',
          l10n.recordLocalLaunches,
          l10n.saveFilesAndFoldersOpenedFromLauncher,
          value?['record_local'] as bool?,
        ),
        _toggle(
          'read_system_xbel',
          l10n.readSystemRecentFilesXbel,
          l10n.optInReadTheDesktopRecentlyUsed,
          value?['read_system_xbel'] as bool?,
        ),
        _toggle(
          'external_enabled',
          l10n.enableExternalProviders,
          l10n.allowLauncherToQueryTheSelectedExternal,
          value?['external_enabled'] as bool?,
        ),
      ],
    ),
    SettingsGroup(
      title: l10n.providers,
      children: [
        _dropdown(
          'file_provider',
          l10n.fileHistoryProvider,
          l10n.independentProviderUsedForRecentFiles,
          value?['file_provider'] as String?,
          _fileProviderLabels,
        ),
        _dropdown(
          'directory_provider',
          l10n.directoryHistoryProvider,
          l10n.independentProviderUsedForRecentFolders,
          value?['directory_provider'] as String?,
          _directoryProviderLabels,
        ),
        _dropdown(
          'external_write_mode',
          l10n.externalProviderWriteMode,
          l10n.controlsWhetherExternalStoresStayReadOnly,
          value?['external_write_mode'] as String?,
          _externalWriteModeLabels,
        ),
      ],
    ),
    SettingsSection(
      title: l10n.providerStatus,
      trailing: TextButton.icon(
        onPressed: _statusBusy || value == null
            ? null
            : () => _loadHistoryStatus(refresh: true),
        icon: const Icon(Icons.refresh_rounded),
        label: Text(_statusBusy ? l10n.refreshing : l10n.refresh),
      ),
      children: [
        if (_statusError case final error?)
          SettingsErrorCard(
            message: l10n.couldNotCheckFilesHistoryStatus(error: error),
            onRetry: _statusBusy || value == null
                ? null
                : () => _loadHistoryStatus(),
          ),
        SettingsSurface(
          padding: .zero,
          child: settingsRows([
            _HistoryStatusRow(
              id: 'file-history-status',
              title: l10n.fileHistoryStatus,
              status: _historyStatus?.file,
              busy: _statusBusy,
            ),
            _HistoryStatusRow(
              id: 'directory-history-status',
              title: l10n.directoryHistoryStatus,
              status: _historyStatus?.directory,
              busy: _statusBusy,
            ),
          ]),
        ),
      ],
    ),
    SettingsGroup(
      title: l10n.retention,
      children: [
        _numberRow(
          _NumberField.retentionDays,
          value?['retention_days'] as int?,
        ),
        _numberRow(
          _NumberField.maxRecordsPerKind,
          value?['max_records_per_kind'] as int?,
        ),
      ],
    ),
    SettingsSection(
      title: l10n.localHistory,
      children: [
        if (_clearError case final error?)
          SettingsErrorCard(
            message: l10n.couldNotClearLauncherFilesHistory(error: error),
            actionLabel: null,
          ),
        SettingsSurface(
          padding: .zero,
          child: SettingRow(
            id: 'clear-launcher-history',
            label: SettingLabel(
              l10n.clearLauncherHistory2,
              description: l10n.removeLaunchersSavedRecentFilesAndFolders,
            ),
            control: SettingsButton(
              variant: .destructive,
              onPressed: _clearBusy ? null : _clearHistory,
              label: l10n.clearHistory,
            ),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _buildPreview(Map<String, dynamic>? value) => [
    SettingsGroup(
      title: l10n.previewPane,
      children: [
        _toggle(
          'show_preview',
          l10n.showFilePreview,
          l10n.displayAPreviewPaneForTheSelected,
          value?['show_preview'] as bool?,
        ),
        _numberRow(_NumberField.textMaxBytes, value?['text_max_bytes'] as int?),
        _numberRow(
          _NumberField.imageMaxBytes,
          value?['image_max_bytes'] as int?,
        ),
      ],
    ),
  ];

  List<Widget> _buildActions(Map<String, dynamic>? value) => [
    SettingsGroup(
      title: l10n.openWith2,
      children: [
        _textRow(_TextField.editor, value?['editor'] as String?),
        _textRow(_TextField.terminal, value?['terminal'] as String?),
        _textRow(_TextField.fileManager, value?['file_manager'] as String?),
      ],
    ),
  ];
}

List<String>? _stringList(Map<String, dynamic>? map, String key) {
  final raw = map?[key];
  return raw is List ? raw.cast<String>() : null;
}

_ProviderStatus? _parseProviderStatus(Object? raw) {
  if (raw is! Map) return null;
  final selected = raw['selected'];
  final effective = raw['effective'];
  final health = raw['health'];
  final reason = raw['reason'];
  if (selected is! String ||
      effective is! String ||
      health is! String ||
      reason is! String) {
    return null;
  }
  return (
    selected: selected,
    effective: effective,
    health: health,
    reason: reason,
  );
}
