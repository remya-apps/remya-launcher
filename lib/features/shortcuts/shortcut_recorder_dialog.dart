import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import 'global_shortcuts_controller.dart';
import 'launcher_shortcuts.dart';
import 'shortcut_binding.dart';

/// XKB keycodes by Flutter physical key; Hyprland resolves them in the active layout.
final _xkbCodes = <PhysicalKeyboardKey, int>{
  for (final entry in kLinuxToPhysicalKey.entries) entry.value: entry.key,
};

/// Opens the recorder dialog to assign a global Hyprland shortcut to [action].
Future<void> showGlobalShortcutDialog(
  BuildContext context, {
  required GlobalShortcutsController controller,
  required GlobalLauncherAction action,
}) => showDialog<void>(
  context: context,
  builder: (_) => _GlobalShortcutDialog(controller: controller, action: action),
);

/// Opens the recorder dialog to edit an in-app Launcher shortcut.
/// Returns the updated [LauncherShortcuts] when saved, or null if cancelled.
Future<LauncherShortcuts?> showInAppShortcutDialog(
  BuildContext context, {
  required ShortcutAction action,
  required LauncherShortcuts current,
}) => showDialog<LauncherShortcuts>(
  context: context,
  builder: (_) => _InAppShortcutDialog(action: action, current: current),
);

class _GlobalShortcutDialog extends StatefulWidget {
  const _GlobalShortcutDialog({required this.controller, required this.action});

  final GlobalShortcutsController controller;
  final GlobalLauncherAction action;

  @override
  State<_GlobalShortcutDialog> createState() => _GlobalShortcutDialogState();
}

class _GlobalShortcutDialogState extends State<_GlobalShortcutDialog> {
  final _recorder = FocusNode(debugLabel: 'global shortcut recorder');
  Map<String, dynamic>? _lookup;
  Set<String> _held = {};
  String? _pendingSuperTap;
  bool _recording = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_setRecording(true));
  }

  @override
  void dispose() {
    if (_recording) {
      unawaited(
        widget.controller.setRecording(false).catchError((Object _) {}),
      );
    }
    _recorder.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _foreignConflicts {
    final existing = widget.controller.bindingsFor(widget.action);
    final raw = (_lookup?['conflicts'] as List? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map((c) => c.cast<String, dynamic>());
    return [
      for (final conflict in raw)
        if (!_isOwnConflict(conflict, existing)) conflict,
    ];
  }

  bool _isOwnConflict(
    Map<String, dynamic> conflict,
    List<GlobalShortcutBinding> existing,
  ) {
    final desc = conflict['description'] as String? ?? '';
    if (widget.action.matchesDescription(desc)) return true;
    final keys = conflict['keys'] as String? ?? '';
    final release = conflict['release'] == true;
    return existing.any(
      (b) => b.keys.toLowerCase() == keys.toLowerCase() && b.release == release,
    );
  }

  String _conflictTitle(Map<String, dynamic> conflict) {
    final desc = (conflict['description'] as String? ?? '').trim();
    if (desc.isNotEmpty) {
      final at = desc.indexOf(': ');
      return at > 0 && at < 24 ? desc.substring(at + 2) : desc;
    }
    final actions = (conflict['actions'] as List? ?? const []).cast<String>();
    return actions.isEmpty
        ? (conflict['keys'] as String? ?? '')
        : actions.join(', ');
  }

  Future<void> _setRecording(bool recording) async {
    try {
      await widget.controller.setRecording(recording);
      if (!mounted) return;
      setState(() {
        _recording = recording;
        _held = {};
        _pendingSuperTap = null;
      });
      if (recording) _recorder.requestFocus();
    } on Object catch (failure) {
      if (mounted) setState(() => _error = '$failure');
    }
  }

  Future<void> _resolve(String keys, {required bool release}) async {
    try {
      final lookup = await widget.controller.lookup(keys, release: release);
      if (!mounted) return;
      setState(() {
        _lookup = lookup;
        _error = null;
      });
    } on Object catch (failure) {
      if (!mounted) return;
      setState(() {
        _lookup = null;
        _error = '$failure';
      });
    }
  }

  Set<String> _modifiers() {
    final keyboard = HardwareKeyboard.instance;
    return {
      if (keyboard.isMetaPressed ||
          keyboard.isLogicalKeyPressed(LogicalKeyboardKey.superKey))
        'SUPER',
      if (keyboard.isControlPressed) 'CTRL',
      if (keyboard.isAltPressed) 'ALT',
      if (keyboard.isShiftPressed) 'SHIFT',
    };
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (!_recording) return .ignored;
    final key = event.logicalKey;
    final mods = _modifiers();
    if (key == LogicalKeyboardKey.escape && mods.isEmpty) {
      if (event is KeyDownEvent) unawaited(_setRecording(false));
      return .handled;
    }
    if (key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight) {
      final superName = key == LogicalKeyboardKey.metaLeft
          ? 'Super_L'
          : 'Super_R';
      if (event is KeyDownEvent) {
        setState(() {
          _held = mods;
          _pendingSuperTap = mods.length <= 1 ? superName : null;
        });
      } else if (event is KeyUpEvent && _pendingSuperTap == superName) {
        _pendingSuperTap = null;
        unawaited(
          _setRecording(false).then((_) => _resolve(superName, release: true)),
        );
      } else {
        setState(() => _held = mods);
      }
      return .handled;
    }
    if (modifierLogicalKeys.contains(key)) {
      _pendingSuperTap = null;
      setState(() => _held = mods);
      return .handled;
    }
    _pendingSuperTap = null;
    final code = _xkbCodes[event.physicalKey];
    if (event is! KeyDownEvent || code == null) return .handled;
    final keys = [
      ...const ['SUPER', 'CTRL', 'ALT', 'SHIFT'].where(mods.contains),
      'code:$code',
    ].join(' + ');
    unawaited(_setRecording(false).then((_) => _resolve(keys, release: false)));
    return .handled;
  }

  Future<void> _save() async {
    final keys = _lookup?['keys'] as String?;
    if (keys == null || _saving) return;
    final release = _lookup?['release'] == true;
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await widget.controller.assign(
      widget.action,
      keys: keys,
      release: release,
      replace: _foreignConflicts.isNotEmpty,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = widget.controller.error;
      });
    }
  }

  List<String> _lookupKeycaps(Map<String, dynamic> lookup) {
    final release = lookup['release'] == true;
    final keys = lookup['keys'] as String? ?? '';
    final modifiers = (lookup['modifiers'] as List? ?? const []).cast<String>();
    final label = lookup['label'] as String? ?? keys;
    return [
      for (final mod in modifiers)
        switch (mod) {
          'SUPER' => 'Super',
          'CTRL' => 'Ctrl',
          'ALT' => 'Alt',
          'SHIFT' => '⇧',
          final other => other,
        },
      if (release && keys == 'Super_L')
        'Super (L)'
      else if (release && keys == 'Super_R')
        'Super (R)'
      else
        label,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final conflicts = _foreignConflicts;
    final lookup = _lookup;
    final ready = lookup != null && !_recording && !_saving;

    final Widget display;
    if (_recording) {
      display = _held.isEmpty
          ? Text(l10n.shortcutGlobalPressPrompt, style: text.bodyLarge)
          : RemyaKeyHint([
              for (final mod in const ['SUPER', 'CTRL', 'ALT', 'SHIFT'])
                if (_held.contains(mod))
                  switch (mod) {
                    'SUPER' => 'Super',
                    'CTRL' => 'Ctrl',
                    'ALT' => 'Alt',
                    _ => '⇧',
                  },
              '…',
            ]);
    } else if (lookup != null) {
      display = RemyaKeyHint(
        _lookupKeycaps(lookup),
        label: lookup['release'] == true ? l10n.shortcutRelease : null,
      );
    } else {
      display = Text(l10n.shortcutGlobalNoKeys, style: text.bodyLarge);
    }

    return AlertDialog(
      title: Text('${l10n.shortcutGlobalDialogTitle}: ${widget.action.title}'),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 14,
          children: [
            Focus(
              focusNode: _recorder,
              onKeyEvent: _onKey,
              child: Container(
                padding: const .all(16),
                decoration: BoxDecoration(
                  color: _recording
                      ? colors.primaryContainer
                      : colors.surfaceContainerHigh,
                  borderRadius: .circular(16),
                ),
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(
                      _recording
                          ? Icons.radio_button_checked_rounded
                          : Icons.keyboard_rounded,
                      color: _recording
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Semantics(liveRegion: true, child: display),
                    ),
                    SettingsButton(
                      key: const ValueKey('global-shortcut-record'),
                      onPressed: _saving
                          ? null
                          : () => unawaited(_setRecording(!_recording)),
                      label: _recording
                          ? l10n.shortcutStop
                          : (lookup == null
                                ? l10n.shortcutRecord
                                : l10n.shortcutRecordAgain),
                    ),
                  ],
                ),
              ),
            ),
            if (_recording)
              Text(l10n.shortcutGlobalRecordingHint, style: text.bodySmall),
            if (conflicts.isNotEmpty)
              Row(
                crossAxisAlignment: .start,
                spacing: 12,
                children: [
                  Icon(Icons.swap_horiz_rounded, color: colors.tertiary),
                  Expanded(
                    child: Text(
                      l10n.shortcutGlobalConflictWarning(
                        targets: conflicts.map(_conflictTitle).join(', '),
                      ),
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
            if (_error case final error?)
              Text(
                error,
                style: text.bodyMedium?.copyWith(color: colors.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('global-shortcut-save'),
          onPressed: ready ? _save : null,
          child: Text(conflicts.isEmpty ? l10n.save : l10n.shortcutReplace),
        ),
      ],
    );
  }
}

class _InAppShortcutDialog extends StatefulWidget {
  const _InAppShortcutDialog({required this.action, required this.current});

  final ShortcutAction action;
  final LauncherShortcuts current;

  @override
  State<_InAppShortcutDialog> createState() => _InAppShortcutDialogState();
}

class _InAppShortcutDialogState extends State<_InAppShortcutDialog> {
  final _recorder = FocusNode(debugLabel: 'in-app shortcut recorder');
  late LauncherShortcut? _captured = widget.current.bindingOf(widget.action);
  bool _recording = true;
  bool _dirty = false;
  List<String> _held = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _recording) _recorder.requestFocus();
    });
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }

  List<ShortcutAction> get _conflicts {
    final binding = _captured;
    if (binding == null) return const [];
    return widget.current.conflictsFor(widget.action, binding);
  }

  List<String> _heldLabels() {
    final keyboard = HardwareKeyboard.instance;
    return [
      if (keyboard.isControlPressed) 'Ctrl',
      if (keyboard.isAltPressed) 'Alt',
      if (keyboard.isShiftPressed) '⇧',
      if (keyboard.isMetaPressed ||
          keyboard.isLogicalKeyPressed(LogicalKeyboardKey.superKey))
        'Super',
    ];
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (!_recording) return .ignored;
    final key = event.logicalKey;
    final held = _heldLabels();
    if (key == LogicalKeyboardKey.escape && held.isEmpty) {
      if (event is KeyDownEvent) {
        setState(() {
          _recording = false;
          _held = const [];
        });
      }
      return .handled;
    }
    if (modifierLogicalKeys.contains(key)) {
      setState(() => _held = held);
      return .handled;
    }
    if (event is! KeyDownEvent) return .handled;
    final binding = LauncherShortcut.fromKeyEvent(event);
    if (binding == null) {
      setState(() => _error = l10n.shortcutValidationReserved);
      return .handled;
    }
    final error = binding.validationError();
    if (error != null) {
      setState(() {
        _error = error;
        _held = const [];
      });
      return .handled;
    }
    setState(() {
      _captured = binding;
      _recording = false;
      _dirty = true;
      _held = const [];
      _error = null;
    });
    return .handled;
  }

  void _toggleRecording() {
    setState(() {
      _recording = !_recording;
      _held = const [];
      _error = null;
    });
    if (_recording) _recorder.requestFocus();
  }

  void _clearBinding() {
    setState(() {
      _captured = null;
      _recording = false;
      _dirty = true;
      _held = const [];
      _error = null;
    });
  }

  void _resetDefault() {
    setState(() {
      _captured = widget.action.defaultBinding;
      _recording = false;
      _dirty = true;
      _held = const [];
      _error = null;
    });
  }

  void _save() {
    Navigator.of(context).pop(
      widget.current.withBinding(
        widget.action,
        _captured,
        clearConflicts: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    final conflicts = _conflicts;
    final currentBinding = widget.current.bindingOf(widget.action);
    final changed = _dirty && _captured != currentBinding;
    final canReset = _captured != widget.action.defaultBinding;

    final Widget display;
    if (_recording) {
      display = _held.isEmpty
          ? Text(l10n.shortcutInAppPressPrompt, style: text.bodyLarge)
          : RemyaKeyHint([..._held, '…']);
    } else if (_captured case final binding?) {
      display = RemyaKeyHint(binding.keycaps);
    } else {
      display = Text(
        l10n.shortcutUnbound,
        style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
      );
    }

    return AlertDialog(
      title: Text('${l10n.shortcutInAppDialogTitle}: ${widget.action.title}'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 14,
          children: [
            Focus(
              focusNode: _recorder,
              onKeyEvent: _onKey,
              child: Container(
                padding: const .all(16),
                decoration: BoxDecoration(
                  color: _recording
                      ? colors.primaryContainer
                      : colors.surfaceContainerHigh,
                  borderRadius: .circular(16),
                ),
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(
                      _recording
                          ? Icons.radio_button_checked_rounded
                          : Icons.keyboard_rounded,
                      color: _recording
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Semantics(liveRegion: true, child: display),
                    ),
                    SettingsButton(
                      key: const ValueKey('inapp-shortcut-record'),
                      onPressed: _toggleRecording,
                      label: _recording
                          ? l10n.shortcutStop
                          : (_captured == null
                                ? l10n.shortcutRecord
                                : l10n.shortcutRecordAgain),
                    ),
                  ],
                ),
              ),
            ),
            if (_recording)
              Text(l10n.shortcutInAppRecordingHint, style: text.bodySmall),
            if (conflicts.isNotEmpty)
              Row(
                crossAxisAlignment: .start,
                spacing: 12,
                children: [
                  Icon(Icons.swap_horiz_rounded, color: colors.tertiary),
                  Expanded(
                    child: Text(
                      l10n.shortcutInAppConflictWarning(
                        targets: conflicts.map((c) => c.title).join(', '),
                      ),
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
            if (_error case final error?)
              Text(
                error,
                style: text.bodyMedium?.copyWith(color: colors.error),
              ),
          ],
        ),
      ),
      actions: [
        if (_captured != null)
          TextButton(
            key: const ValueKey('inapp-shortcut-clear'),
            onPressed: _clearBinding,
            child: Text(l10n.shortcutClear),
          ),
        if (canReset)
          TextButton(
            key: const ValueKey('inapp-shortcut-reset'),
            onPressed: _resetDefault,
            child: Text(l10n.resetToDefault),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('inapp-shortcut-save'),
          onPressed: !_recording && changed ? _save : null,
          child: Text(conflicts.isEmpty ? l10n.save : l10n.shortcutReplace),
        ),
      ],
    );
  }
}
