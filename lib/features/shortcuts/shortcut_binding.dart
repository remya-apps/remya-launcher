import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';

/// Modifier keys that cannot complete an in-app key combination on their own.
final modifierLogicalKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.shiftLeft,
  LogicalKeyboardKey.shiftRight,
  LogicalKeyboardKey.controlLeft,
  LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.altLeft,
  LogicalKeyboardKey.altRight,
  LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight,
  LogicalKeyboardKey.superKey,
  LogicalKeyboardKey.hyper,
  LogicalKeyboardKey.capsLock,
  LogicalKeyboardKey.numLock,
  LogicalKeyboardKey.scrollLock,
  LogicalKeyboardKey.fn,
};

const _tokenToKey = <String, LogicalKeyboardKey>{
  'A': LogicalKeyboardKey.keyA,
  'B': LogicalKeyboardKey.keyB,
  'C': LogicalKeyboardKey.keyC,
  'D': LogicalKeyboardKey.keyD,
  'E': LogicalKeyboardKey.keyE,
  'F': LogicalKeyboardKey.keyF,
  'G': LogicalKeyboardKey.keyG,
  'H': LogicalKeyboardKey.keyH,
  'I': LogicalKeyboardKey.keyI,
  'J': LogicalKeyboardKey.keyJ,
  'K': LogicalKeyboardKey.keyK,
  'L': LogicalKeyboardKey.keyL,
  'M': LogicalKeyboardKey.keyM,
  'N': LogicalKeyboardKey.keyN,
  'O': LogicalKeyboardKey.keyO,
  'P': LogicalKeyboardKey.keyP,
  'Q': LogicalKeyboardKey.keyQ,
  'R': LogicalKeyboardKey.keyR,
  'S': LogicalKeyboardKey.keyS,
  'T': LogicalKeyboardKey.keyT,
  'U': LogicalKeyboardKey.keyU,
  'V': LogicalKeyboardKey.keyV,
  'W': LogicalKeyboardKey.keyW,
  'X': LogicalKeyboardKey.keyX,
  'Y': LogicalKeyboardKey.keyY,
  'Z': LogicalKeyboardKey.keyZ,
  '0': LogicalKeyboardKey.digit0,
  '1': LogicalKeyboardKey.digit1,
  '2': LogicalKeyboardKey.digit2,
  '3': LogicalKeyboardKey.digit3,
  '4': LogicalKeyboardKey.digit4,
  '5': LogicalKeyboardKey.digit5,
  '6': LogicalKeyboardKey.digit6,
  '7': LogicalKeyboardKey.digit7,
  '8': LogicalKeyboardKey.digit8,
  '9': LogicalKeyboardKey.digit9,
  'F1': LogicalKeyboardKey.f1,
  'F2': LogicalKeyboardKey.f2,
  'F3': LogicalKeyboardKey.f3,
  'F4': LogicalKeyboardKey.f4,
  'F5': LogicalKeyboardKey.f5,
  'F6': LogicalKeyboardKey.f6,
  'F7': LogicalKeyboardKey.f7,
  'F8': LogicalKeyboardKey.f8,
  'F9': LogicalKeyboardKey.f9,
  'F10': LogicalKeyboardKey.f10,
  'F11': LogicalKeyboardKey.f11,
  'F12': LogicalKeyboardKey.f12,
  'Enter': LogicalKeyboardKey.enter,
  'Tab': LogicalKeyboardKey.tab,
  'Space': LogicalKeyboardKey.space,
  'Delete': LogicalKeyboardKey.delete,
  'Backspace': LogicalKeyboardKey.backspace,
  'Insert': LogicalKeyboardKey.insert,
  'Home': LogicalKeyboardKey.home,
  'End': LogicalKeyboardKey.end,
  'PageUp': LogicalKeyboardKey.pageUp,
  'PageDown': LogicalKeyboardKey.pageDown,
  'Left': LogicalKeyboardKey.arrowLeft,
  'Right': LogicalKeyboardKey.arrowRight,
  'Up': LogicalKeyboardKey.arrowUp,
  'Down': LogicalKeyboardKey.arrowDown,
  ',': LogicalKeyboardKey.comma,
  '.': LogicalKeyboardKey.period,
  '/': LogicalKeyboardKey.slash,
  ';': LogicalKeyboardKey.semicolon,
  "'": LogicalKeyboardKey.quoteSingle,
  '[': LogicalKeyboardKey.bracketLeft,
  ']': LogicalKeyboardKey.bracketRight,
  r'\': LogicalKeyboardKey.backslash,
  '-': LogicalKeyboardKey.minus,
  '=': LogicalKeyboardKey.equal,
  '`': LogicalKeyboardKey.backquote,
};

final _keyToToken = <LogicalKeyboardKey, String>{
  for (final entry in _tokenToKey.entries) entry.value: entry.key,
};

final _quickPickDigits = <LogicalKeyboardKey>{
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
};

final _standaloneAllowedKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.f1,
  LogicalKeyboardKey.f2,
  LogicalKeyboardKey.f3,
  LogicalKeyboardKey.f4,
  LogicalKeyboardKey.f5,
  LogicalKeyboardKey.f6,
  LogicalKeyboardKey.f7,
  LogicalKeyboardKey.f8,
  LogicalKeyboardKey.f9,
  LogicalKeyboardKey.f10,
  LogicalKeyboardKey.f11,
  LogicalKeyboardKey.f12,
  LogicalKeyboardKey.delete,
  LogicalKeyboardKey.insert,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
  LogicalKeyboardKey.pageUp,
  LogicalKeyboardKey.pageDown,
};

final _reservedBareKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.escape,
  LogicalKeyboardKey.backspace,
  LogicalKeyboardKey.tab,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
};

/// Normalizes a logical key (such as numpad enter) to its canonical binding key.
LogicalKeyboardKey normalizeShortcutKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.numpadEnter ? LogicalKeyboardKey.enter : key;

/// One immutable in-app keyboard shortcut combination.
class LauncherShortcut {
  const LauncherShortcut(
    this.key, {
    this.ctrl = false,
    this.alt = false,
    this.shift = false,
    this.meta = false,
  });

  final LogicalKeyboardKey key;
  final bool ctrl;
  final bool alt;
  final bool shift;
  final bool meta;

  /// Canonical token for [key], or null if unsupported.
  String? get token => _keyToToken[normalizeShortcutKey(key)];

  /// Keycap label for [key] matching Launcher's visual conventions.
  String get keyLabel => switch (token) {
    'Enter' => '↵',
    'Delete' => 'Del',
    'Backspace' => '⌫',
    'Left' => '←',
    'Right' => '→',
    'Up' => '↑',
    'Down' => '↓',
    'PageUp' => 'PgUp',
    'PageDown' => 'PgDn',
    final value? => value,
    null => key.keyLabel,
  };

  /// Keycap list for [RemyaKeyHint].
  List<String> get keycaps => [
    if (ctrl) 'Ctrl',
    if (alt) 'Alt',
    if (shift) '⇧',
    if (meta) 'Super',
    keyLabel,
  ];

  /// Human-readable label for search matching and accessibility.
  String get displayLabel => [
    if (ctrl) 'Ctrl',
    if (alt) 'Alt',
    if (shift) 'Shift',
    if (meta) 'Super',
    token ?? keyLabel,
  ].join('+');

  /// Canonical string stored in Remya Core app preferences.
  String serialize() {
    final keyToken = token;
    if (keyToken == null) return '';
    return [
      if (ctrl) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      if (meta) 'Super',
      keyToken,
    ].join('+');
  }

  /// Whether this binding matches the pressed [logicalKey] and modifiers.
  bool matchesPressed(
    LogicalKeyboardKey logicalKey, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    bool meta = false,
  }) =>
      normalizeShortcutKey(logicalKey) == normalizeShortcutKey(key) &&
      this.ctrl == ctrl &&
      this.shift == shift &&
      this.alt == alt &&
      this.meta == meta;

  /// Whether this binding matches [event] with the current hardware modifiers.
  bool matchesEvent(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    return matchesPressed(
      event.logicalKey,
      ctrl: keyboard.isControlPressed,
      shift: keyboard.isShiftPressed,
      alt: keyboard.isAltPressed,
      meta:
          keyboard.isMetaPressed ||
          keyboard.isLogicalKeyPressed(LogicalKeyboardKey.superKey),
    );
  }

  /// Whether this binding is still held (for hold-to-reveal shortcuts).
  bool isHeld(HardwareKeyboard keyboard) {
    final pressed = keyboard.logicalKeysPressed;
    final keyDown =
        pressed.contains(key) ||
        (key == LogicalKeyboardKey.enter &&
            pressed.contains(LogicalKeyboardKey.numpadEnter));
    if (!keyDown) return false;
    if (ctrl != keyboard.isControlPressed) return false;
    if (alt != keyboard.isAltPressed) return false;
    if (shift != keyboard.isShiftPressed) return false;
    final metaPressed =
        keyboard.isMetaPressed ||
        keyboard.isLogicalKeyPressed(LogicalKeyboardKey.superKey);
    return meta == metaPressed;
  }

  /// Whether this shortcut is a plain `Ctrl+C` (which yields to text selection copy).
  bool get isCopySelectionShortcut =>
      ctrl && !alt && !shift && !meta && key == LogicalKeyboardKey.keyC;

  /// Validates whether this binding is allowed as an in-app Launcher shortcut.
  /// Returns null when valid, or a localized error message when invalid.
  String? validationError() {
    final normalized = normalizeShortcutKey(key);
    if (modifierLogicalKeys.contains(normalized)) {
      return l10n.shortcutValidationModifierOnly;
    }
    if (token == null) return l10n.shortcutValidationReserved;
    final hasPrimaryMod = ctrl || alt || meta;
    if (!hasPrimaryMod &&
        (_reservedBareKeys.contains(normalized) ||
            (shift && normalized == LogicalKeyboardKey.tab))) {
      return l10n.shortcutValidationReserved;
    }
    if (alt &&
        !ctrl &&
        !shift &&
        !meta &&
        _quickPickDigits.contains(normalized)) {
      return l10n.shortcutValidationQuickPick;
    }
    if (!hasPrimaryMod && !_standaloneAllowedKeys.contains(normalized)) {
      return l10n.shortcutValidationNeedsModifier;
    }
    return null;
  }

  /// Parses a canonical string like `Ctrl+Shift+C` into a [LauncherShortcut].
  static LauncherShortcut? parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split('+');
    var ctrl = false;
    var alt = false;
    var shift = false;
    var meta = false;
    for (var i = 0; i < parts.length - 1; i++) {
      switch (parts[i]) {
        case 'Ctrl':
          if (ctrl) return null;
          ctrl = true;
        case 'Alt':
          if (alt) return null;
          alt = true;
        case 'Shift':
          if (shift) return null;
          shift = true;
        case 'Super':
          if (meta) return null;
          meta = true;
        default:
          return null;
      }
    }
    final key = _tokenToKey[parts.last];
    if (key == null) return null;
    return LauncherShortcut(
      key,
      ctrl: ctrl,
      alt: alt,
      shift: shift,
      meta: meta,
    );
  }

  /// Captures a [LauncherShortcut] from a Flutter [KeyDownEvent], or null for
  /// unsupported or modifier-only keys.
  static LauncherShortcut? fromKeyEvent(KeyEvent event) {
    final normalized = normalizeShortcutKey(event.logicalKey);
    if (modifierLogicalKeys.contains(normalized)) return null;
    if (!_keyToToken.containsKey(normalized)) return null;
    final keyboard = HardwareKeyboard.instance;
    return LauncherShortcut(
      normalized,
      ctrl: keyboard.isControlPressed,
      alt: keyboard.isAltPressed,
      shift: keyboard.isShiftPressed,
      meta:
          keyboard.isMetaPressed ||
          keyboard.isLogicalKeyPressed(LogicalKeyboardKey.superKey),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LauncherShortcut &&
      normalizeShortcutKey(other.key) == normalizeShortcutKey(key) &&
      other.ctrl == ctrl &&
      other.alt == alt &&
      other.shift == shift &&
      other.meta == meta;

  @override
  int get hashCode =>
      Object.hash(normalizeShortcutKey(key), ctrl, alt, shift, meta);

  @override
  String toString() => serialize();
}
