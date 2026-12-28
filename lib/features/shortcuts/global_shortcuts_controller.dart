import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:remya_client/remya_client.dart';

import '../../l10n/l10n.dart';

/// The desktop-wide Hyprland launch entrypoints for Remy'a Launcher.
enum GlobalLauncherAction {
  toggle(
    flag: '--toggle',
    canonicalDescription: 'Remya: Toggle launcher',
    matchDescriptions: ['remya: toggle launcher'],
  ),
  clipboard(
    flag: '--clipboard',
    canonicalDescription: 'Remya: Open clipboard history',
    matchDescriptions: ['remya: open clipboard history'],
  ),
  characters(
    flag: '--characters',
    canonicalDescription: 'Remya: Open characters',
    matchDescriptions: [
      'remya: open characters',
      'remya: open character picker',
    ],
  );

  const GlobalLauncherAction({
    required this.flag,
    required this.canonicalDescription,
    required this.matchDescriptions,
  });

  final String flag;
  final String canonicalDescription;
  final List<String> matchDescriptions;

  String get title => switch (this) {
    .toggle => l10n.shortcutGlobalToggleTitle,
    .clipboard => l10n.shortcutGlobalClipboardTitle,
    .characters => l10n.shortcutGlobalCharactersTitle,
  };

  String get description => switch (this) {
    .toggle => l10n.shortcutGlobalToggleDesc,
    .clipboard => l10n.shortcutGlobalClipboardDesc,
    .characters => l10n.shortcutGlobalCharactersDesc,
  };

  bool matchesDescription(String text) {
    final normalized = text.trim().toLowerCase();
    return matchDescriptions.contains(normalized);
  }

  bool matchesCommand(String command) {
    final trimmed = command.trim();
    if (!trimmed.contains('remya_launcher')) return false;
    return RegExp('(?:^|\\s)${RegExp.escape(flag)}(?:\\s|\$)')
        .hasMatch(trimmed);
  }
}

/// One active Hyprland binding belonging to a [GlobalLauncherAction].
class GlobalShortcutBinding {
  const GlobalShortcutBinding({
    required this.keys,
    required this.modifiers,
    required this.label,
    required this.release,
    required this.custom,
    this.command = '',
    this.description = '',
  });

  final String keys;
  final List<String> modifiers;
  final String label;
  final bool release;
  final bool custom;
  final String command;
  final String description;

  /// Keycaps suitable for [RemyaKeyHint].
  List<String> get keycaps => [
    for (final mod in modifiers)
      if (!(release && mod == 'SUPER' && _isSuperKey(keys)))
        _modifierLabel(mod),
    if (release && keys.toLowerCase().contains('super_l'))
      'Super (L)'
    else if (release && keys.toLowerCase().contains('super_r'))
      'Super (R)'
    else
      label,
  ];
}

/// One disabled Hyprland binding that can be restored.
class DisabledGlobalShortcut {
  const DisabledGlobalShortcut({
    required this.keys,
    required this.modifiers,
    required this.label,
  });

  final String keys;
  final List<String> modifiers;
  final String label;

  List<String> get keycaps => [
    for (final mod in modifiers) _modifierLabel(mod),
    label,
  ];
}

String _modifierLabel(String mod) => switch (mod) {
  'SUPER' => 'Super',
  'CTRL' => 'Ctrl',
  'ALT' => 'Alt',
  'SHIFT' => '⇧',
  final other => other,
};

bool _isSuperKey(String keys) {
  final last = keys.split('+').last.trim().toLowerCase();
  return last == 'super_l' || last == 'super_r';
}

/// Resolves the command string written to Hyprland `hl.dsp.exec_cmd(...)` for [flag].
String resolveLauncherCommand(
  String flag, {
  String? executable,
  Map<String, String>? environment,
}) {
  final resolved = executable ?? Platform.resolvedExecutable;
  final env = environment ?? Platform.environment;
  if (_symlinkTargets('/usr/bin/remya_launcher', resolved)) {
    return 'remya_launcher $flag';
  }
  final home = env['HOME'];
  if (home != null && home.startsWith('/')) {
    final localBin = '$home/.local/bin/remya_launcher';
    if (_symlinkTargets(localBin, resolved)) {
      return '"$localBin" $flag';
    }
  }
  if (resolved.endsWith('/remya_launcher')) {
    return '"$resolved" $flag';
  }
  if (home != null &&
      home.startsWith('/') &&
      File('$home/.local/bin/remya_launcher').existsSync()) {
    return '"$home/.local/bin/remya_launcher" $flag';
  }
  return 'remya_launcher $flag';
}

bool _symlinkTargets(String candidate, String resolved) {
  try {
    final file = File(candidate);
    return file.existsSync() && file.resolveSymbolicLinksSync() == resolved;
  } on FileSystemException {
    return false;
  }
}

/// Reads and updates global Hyprland launch shortcuts through Remya Core's `input` API.
class GlobalShortcutsController extends ChangeNotifier {
  GlobalShortcutsController({
    required this.client,
    String Function(String flag)? commandBuilder,
  }) : _commandBuilder = commandBuilder ?? resolveLauncherCommand;

  final SettingsClient client;
  final String Function(String flag) _commandBuilder;

  Map<String, dynamic> _state = const {};
  bool _loading = true;
  bool _busy = false;
  bool _disposed = false;
  String? _error;

  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;
  String? get writeBlocked => _state['write_blocked'] as String?;
  bool get hasConflict => _state['conflict'] == true;
  bool get canEdit =>
      !_loading &&
      !_busy &&
      _error == null &&
      writeBlocked == null &&
      !hasConflict;

  List<Map<String, dynamic>> _list(String key) => [
    for (final item in (_state[key] as List?) ?? const [])
      if (item is Map) item.cast<String, dynamic>(),
  ];

  /// Active Hyprland bindings matching [action], combining custom and user-defined binds.
  List<GlobalShortcutBinding> bindingsFor(GlobalLauncherAction action) {
    final result = <GlobalShortcutBinding>[];
    final seenKeys = <String>{};
    for (final item in _list('custom')) {
      final command = item['command'] as String? ?? '';
      final description = item['description'] as String? ?? '';
      if (!action.matchesCommand(command) &&
          !action.matchesDescription(description)) {
        continue;
      }
      final keys = item['keys'] as String? ?? '';
      if (keys.isEmpty) continue;
      final release = item['release'] == true;
      seenKeys.add('${_normalizedKeySignature(keys, release)}|$release');
      result.add(
        GlobalShortcutBinding(
          keys: keys,
          modifiers: (item['modifiers'] as List? ?? const []).cast<String>(),
          label: item['label'] as String? ?? keys,
          release: release,
          custom: true,
          command: command,
          description: description,
        ),
      );
    }
    for (final item in _list('shortcuts')) {
      if ((item['submap'] as String? ?? '').isNotEmpty) continue;
      final description = item['description'] as String? ?? '';
      if (!action.matchesDescription(description)) continue;
      final keys = item['keys'] as String? ?? '';
      if (keys.isEmpty) continue;
      final release = item['release'] == true;
      final sig = '${_normalizedKeySignature(keys, release)}|$release';
      if (seenKeys.contains(sig)) continue;
      result.add(
        GlobalShortcutBinding(
          keys: keys,
          modifiers: (item['modifiers'] as List? ?? const []).cast<String>(),
          label: item['label'] as String? ?? keys,
          release: release,
          custom: item['custom'] == true,
          description: description,
        ),
      );
    }
    return result;
  }

  /// Disabled Hyprland shortcuts that can be restored.
  List<DisabledGlobalShortcut> get disabledShortcuts => [
    for (final item in _list('disabled'))
      if ((item['keys'] as String? ?? '').isNotEmpty)
        DisabledGlobalShortcut(
          keys: item['keys'] as String,
          modifiers: (item['modifiers'] as List? ?? const []).cast<String>(),
          label: item['label'] as String? ?? item['keys'] as String,
        ),
  ];

  Future<void> reload() async {
    if (_disposed) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final state = await client.readHyprOptions('input');
      if (_disposed) return;
      _state = state;
      _error = state['error'] as String?;
    } on Object catch (failure) {
      if (_disposed) return;
      _error = '$failure';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setRecording(bool recording) async {
    await client.recordShortcut(recording);
  }

  Future<Map<String, dynamic>> lookup(String keys, {bool release = false}) =>
      client.lookupShortcut(keys, release: release);

  /// Assigns [keys] (with optional [release]) to [action], replacing any previous
  /// binding for [action] and optionally replacing conflicting shortcuts.
  Future<bool> assign(
    GlobalLauncherAction action, {
    required String keys,
    required bool release,
    required bool replace,
  }) async {
    if (_disposed) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final existing = bindingsFor(action);
      final customExisting = existing.where((b) => b.custom).toList();
      final userExisting = existing.where((b) => !b.custom).toList();
      final targetSig = '${_normalizedKeySignature(keys, release)}|$release';

      // Turn off any user-config bindings for this same action whose combo differs.
      for (final old in userExisting) {
        final oldSig =
            '${_normalizedKeySignature(old.keys, old.release)}|${old.release}';
        if (oldSig != targetSig) {
          _state = await client.setInput(disableShortcutId, {
            'keys': old.keys,
            'disabled': true,
          });
        }
      }

      // Remove extra custom bindings for this action beyond the first one we edit.
      final primaryCustom = customExisting.firstOrNull;
      for (final extra in customExisting.skip(1)) {
        _state = await client.setInput(removeShortcutId, {
          'keys': extra.keys,
          if (extra.release) 'release': true,
        });
      }

      _state = await client.setInput(addShortcutId, {
        'keys': keys,
        'action': 'command',
        'command': _commandBuilder(action.flag),
        'description': action.canonicalDescription,
        if (release) 'release': true,
        'replace':
            replace ||
            userExisting.any(
              (old) =>
                  '${_normalizedKeySignature(old.keys, old.release)}|${old.release}' ==
                  targetSig,
            ),
        if (primaryCustom != null) 'previous': primaryCustom.keys,
        if (primaryCustom != null) 'previous_release': primaryCustom.release,
      });
      _error = _state['error'] as String?;
      return _error == null;
    } on Object catch (failure) {
      if (!_disposed) _error = '$failure';
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  /// Removes custom bindings and disables user-config bindings for [action].
  Future<bool> clear(GlobalLauncherAction action) async {
    if (_disposed) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final existing = bindingsFor(action);
      for (final binding in existing) {
        if (binding.custom) {
          _state = await client.setInput(removeShortcutId, {
            'keys': binding.keys,
            if (binding.release) 'release': true,
          });
        } else {
          _state = await client.setInput(disableShortcutId, {
            'keys': binding.keys,
            'disabled': true,
          });
        }
      }
      _error = _state['error'] as String?;
      return _error == null;
    } on Object catch (failure) {
      if (!_disposed) _error = '$failure';
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> restoreDisabled(String keys) async {
    if (_disposed) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _state = await client.setInput(disableShortcutId, {
        'keys': keys,
        'disabled': false,
      });
      _error = _state['error'] as String?;
      return _error == null;
    } on Object catch (failure) {
      if (!_disposed) _error = '$failure';
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> resolveConflict(String source) async {
    if (_disposed) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _state = await client.resolveHyprOptions('input', source);
      _error = _state['error'] as String?;
      return _error == null;
    } on Object catch (failure) {
      if (!_disposed) _error = '$failure';
      return false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

String _normalizedKeySignature(String keys, bool release) {
  final parts = keys
      .split('+')
      .map((part) => part.trim().toLowerCase())
      .where((part) => part.isNotEmpty)
      .toList();
  if (release &&
      parts.length == 1 &&
      (parts.single == 'super_l' || parts.single == 'super_r')) {
    return 'super+${parts.single}';
  }
  return parts.join('+');
}
