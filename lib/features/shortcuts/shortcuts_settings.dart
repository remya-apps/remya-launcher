import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import 'global_shortcuts_controller.dart';
import 'launcher_shortcuts.dart';
import 'shortcut_recorder_dialog.dart';
import 'shortcuts_preferences.dart';

RemyaSettingsPage shortcutsSettingsPage(SettingsClient client) =>
    RemyaSettingsPage(
      id: shortcutsSettingsPageId,
      title: l10n.shortcuts,
      icon: Icons.keyboard_rounded,
      category: .system,
      builder: (_) => _ShortcutsSettingsPage(client: client),
    );

class _ShortcutsSettingsPage extends StatefulWidget {
  const _ShortcutsSettingsPage({required this.client});

  final SettingsClient client;

  @override
  State<_ShortcutsSettingsPage> createState() => _ShortcutsSettingsPageState();
}

class _ShortcutsSettingsPageState extends State<_ShortcutsSettingsPage> {
  late final _global = GlobalShortcutsController(client: widget.client)
    ..reload();
  late final _inApp = LauncherShortcutsController(client: widget.client)
    ..start();
  final _search = TextEditingController();
  final _clearedGlobalKeys = <String>{};

  @override
  void dispose() {
    _global.dispose();
    _inApp.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _editGlobal(GlobalLauncherAction action) =>
      showGlobalShortcutDialog(context, controller: _global, action: action);

  Future<void> _clearGlobal(GlobalLauncherAction action) async {
    final existing = _global.bindingsFor(action);
    final userKeys = [
      for (final b in existing)
        if (!b.custom) b.keys,
    ];
    final ok = await _global.clear(action);
    if (ok && mounted && userKeys.isNotEmpty) {
      setState(() => _clearedGlobalKeys.addAll(userKeys));
    }
  }

  Future<void> _restoreGlobal(String keys) async {
    final ok = await _global.restoreDisabled(keys);
    if (ok && mounted) {
      setState(() => _clearedGlobalKeys.remove(keys));
    }
  }

  Future<void> _editInApp(ShortcutAction action) async {
    final updated = await showInAppShortcutDialog(
      context,
      action: action,
      current: _inApp.shortcuts,
    );
    if (updated == null || !mounted) return;
    await _inApp.save(updated);
  }

  Future<void> _resetAction(ShortcutAction action) async {
    final updated = _inApp.shortcuts.resetAction(action);
    await _inApp.save(updated);
  }

  Future<void> _resetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.restart_alt_rounded),
        title: Text(l10n.resetAllShortcutsTitle),
        content: Text(l10n.resetAllShortcutsBody),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.resetAll),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _inApp.save(const LauncherShortcuts.defaults());
  }

  bool _matchesSearch(ShortcutAction action) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return true;
    final binding = _inApp.shortcuts.bindingOf(action);
    final haystack = [
      action.title,
      action.description ?? '',
      action.group.title,
      binding?.displayLabel ?? l10n.shortcutUnbound,
      ...(binding?.keycaps ?? const <String>[]),
    ].join(' ').toLowerCase();
    return haystack.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([_global, _inApp]),
      builder: (context, _) {
        final shortcuts = _inApp.shortcuts;
        final restorable = _global.disabledShortcuts
            .where((item) => _clearedGlobalKeys.contains(item.keys))
            .toList();
        final groups = [
          for (final group in ShortcutGroup.values)
            (
              group,
              ShortcutAction.inGroup(group).where(_matchesSearch).toList(),
            ),
        ].where((entry) => entry.$2.isNotEmpty).toList();

        return Column(
          crossAxisAlignment: .stretch,
          spacing: 16,
          children: [
            Text(l10n.shortcutsPageIntro, style: text.bodyMedium),
            SettingsSection(
              title: l10n.globalShortcuts,
              children: [
                if (_global.loading) const RemyaLoadingBar(),
                if (_global.error case final error?)
                  SettingsErrorCard(
                    message: l10n.shortcutGlobalUnavailable(error: error),
                    onRetry: _global.busy ? null : _global.reload,
                  ),
                if (_global.hasConflict)
                  SettingsSurface(
                    child: Column(
                      crossAxisAlignment: .start,
                      spacing: 12,
                      children: [
                        Text(
                          l10n.shortcutGlobalConflict,
                          style: text.bodyMedium,
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SettingsButton(
                              onPressed: _global.busy
                                  ? null
                                  : () => unawaited(
                                      _global.resolveConflict('system'),
                                    ),
                              label: l10n.shortcutGlobalUseSystem,
                            ),
                            SettingsButton(
                              onPressed: _global.busy
                                  ? null
                                  : () => unawaited(
                                      _global.resolveConflict('settings'),
                                    ),
                              label: l10n.shortcutGlobalUseSaved,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (_global.writeBlocked case final blocked?)
                  SettingsErrorCard(message: blocked, actionLabel: null),
                SettingsSurface(
                  padding: .zero,
                  child: settingsRows([
                    for (final action in GlobalLauncherAction.values)
                      _GlobalShortcutRow(
                        action: action,
                        bindings: _global.bindingsFor(action),
                        enabled: _global.canEdit,
                        onChange: () => unawaited(_editGlobal(action)),
                        onClear: () => unawaited(_clearGlobal(action)),
                      ),
                  ]),
                ),
                if (restorable.isNotEmpty)
                  SettingsSurface(
                    padding: .zero,
                    child: settingsRows([
                      for (final disabled in restorable)
                        SettingRow(
                          id: 'restore-${disabled.keys}',
                          label: SettingLabel(
                            l10n.shortcutGlobalDisabledTitle,
                            description: l10n.shortcutGlobalDisabledDesc,
                          ),
                          control: Row(
                            mainAxisSize: .min,
                            spacing: 10,
                            children: [
                              RemyaKeyHint(disabled.keycaps),
                              SettingsButton(
                                onPressed: _global.canEdit
                                    ? () => unawaited(
                                        _restoreGlobal(disabled.keys),
                                      )
                                    : null,
                                label: l10n.restore,
                              ),
                            ],
                          ),
                        ),
                    ]),
                  ),
              ],
            ),
            SettingsSection(
              title: l10n.inAppShortcuts,
              trailing: shortcuts.hasCustomizations
                  ? TextButton.icon(
                      key: const ValueKey('shortcuts-reset-all'),
                      onPressed: _inApp.saving ? null : _resetAll,
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: Text(l10n.resetAll),
                    )
                  : null,
              children: [
                if (_inApp.loading) const RemyaLoadingBar(),
                if (_inApp.error case final error?)
                  SettingsErrorCard(
                    message: error,
                    onRetry: _inApp.saving ? null : _inApp.retry,
                  ),
                SearchBar(
                  key: const ValueKey('shortcuts-search'),
                  controller: _search,
                  hintText: l10n.searchShortcuts,
                  leading: const Icon(Icons.search_rounded),
                  trailing: _search.text.isEmpty
                      ? null
                      : [
                          IconButton(
                            tooltip: l10n.clear,
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (_) => setState(() {}),
                ),
                if (groups.isEmpty)
                  Padding(
                    padding: const .symmetric(vertical: 12),
                    child: Text(l10n.noShortcutMatches, style: text.bodyMedium),
                  ),
                for (final (group, actions) in groups)
                  SettingsGroup(
                    title: group.title,
                    children: [
                      for (final action in actions)
                        _InAppShortcutRow(
                          action: action,
                          shortcuts: shortcuts,
                          enabled: !_inApp.loading && !_inApp.saving,
                          onChange: () => unawaited(_editInApp(action)),
                          onReset: () => unawaited(_resetAction(action)),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _GlobalShortcutRow extends StatelessWidget {
  const _GlobalShortcutRow({
    required this.action,
    required this.bindings,
    required this.enabled,
    required this.onChange,
    required this.onClear,
  });

  final GlobalLauncherAction action;
  final List<GlobalShortcutBinding> bindings;
  final bool enabled;
  final VoidCallback onChange;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall;
    return SettingRow(
      id: 'global-${action.name}',
      label: SettingLabel(action.title, description: action.description),
      control: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: .center,
        alignment: .end,
        children: [
          if (bindings.isEmpty)
            Text(l10n.shortcutNotSet, style: muted)
          else
            for (final binding in bindings)
              RemyaKeyHint(
                binding.keycaps,
                label: binding.release ? l10n.shortcutRelease : null,
              ),
          if (bindings.isNotEmpty)
            IconButton(
              key: ValueKey('global-clear-${action.name}'),
              tooltip: l10n.shortcutClear,
              onPressed: enabled ? onClear : null,
              icon: const Icon(Icons.close_rounded),
            ),
          SettingsButton(
            key: ValueKey('global-change-${action.name}'),
            onPressed: enabled ? onChange : null,
            label: bindings.isEmpty ? l10n.shortcutSet : l10n.shortcutChange,
          ),
        ],
      ),
    );
  }
}

class _InAppShortcutRow extends StatelessWidget {
  const _InAppShortcutRow({
    required this.action,
    required this.shortcuts,
    required this.enabled,
    required this.onChange,
    required this.onReset,
  });

  final ShortcutAction action;
  final LauncherShortcuts shortcuts;
  final bool enabled;
  final VoidCallback onChange;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final binding = shortcuts.bindingOf(action);
    final customized = shortcuts.isCustomized(action);
    final muted = Theme.of(context).textTheme.bodySmall;
    return SettingRow(
      id: action.id,
      label: SettingLabel(action.title, description: action.description),
      control: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          if (binding == null)
            Text(l10n.shortcutUnbound, style: muted)
          else
            RemyaKeyHint(binding.keycaps),
          if (customized)
            IconButton(
              key: ValueKey('reset-${action.id}'),
              tooltip: l10n.resetToDefault,
              onPressed: enabled ? onReset : null,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
          SettingsButton(
            key: ValueKey('change-${action.id}'),
            onPressed: enabled ? onChange : null,
            label: binding == null ? l10n.shortcutSet : l10n.shortcutChange,
          ),
        ],
      ),
    );
  }
}
