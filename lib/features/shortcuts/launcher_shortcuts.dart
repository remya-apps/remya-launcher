import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';
import 'shortcut_binding.dart';

/// Logical scope groups for in-app shortcuts.
/// Shortcuts in [general] conflict with every scope; shortcuts in different
/// non-general scopes do not conflict with each other.
enum ShortcutGroup {
  general,
  apps,
  files,
  web,
  calculator,
  clipboard,
  windows,
  characters;

  String get title => switch (this) {
    .general => l10n.shortcutGroupGeneral,
    .apps => l10n.shortcutGroupApps,
    .files => l10n.shortcutGroupFiles,
    .web => l10n.shortcutGroupWeb,
    .calculator => l10n.shortcutGroupCalculator,
    .clipboard => l10n.shortcutGroupClipboard,
    .windows => l10n.shortcutGroupWindows,
    .characters => l10n.shortcutGroupCharacters,
  };
}

/// Every customizable in-app Launcher shortcut action with its stable ID,
/// conflict group, and default binding.
enum ShortcutAction {
  // General & navigation
  nextScope(
    'general.nextScope',
    .general,
    LauncherShortcut(LogicalKeyboardKey.tab, ctrl: true),
  ),
  previousScope(
    'general.previousScope',
    .general,
    LauncherShortcut(LogicalKeyboardKey.tab, ctrl: true, shift: true),
  ),
  openSettings(
    'general.openSettings',
    .general,
    LauncherShortcut(LogicalKeyboardKey.comma, ctrl: true),
  ),
  openActions(
    'general.openActions',
    .general,
    LauncherShortcut(LogicalKeyboardKey.keyK, ctrl: true),
  ),
  cycleFilter(
    'general.cycleFilter',
    .general,
    LauncherShortcut(LogicalKeyboardKey.keyF, ctrl: true),
  ),
  previousFilter(
    'general.previousFilter',
    .general,
    LauncherShortcut(LogicalKeyboardKey.keyF, ctrl: true, shift: true),
  ),
  searchFileContents(
    'general.searchFileContents',
    .general,
    LauncherShortcut(LogicalKeyboardKey.keyG, ctrl: true),
  ),
  scopeAll(
    'general.scopeAll',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit1, ctrl: true),
  ),
  scopeApps(
    'general.scopeApps',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit2, ctrl: true),
  ),
  scopeFiles(
    'general.scopeFiles',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit3, ctrl: true),
  ),
  scopeWeb(
    'general.scopeWeb',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit4, ctrl: true),
  ),
  scopeCalculator(
    'general.scopeCalculator',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit5, ctrl: true),
  ),
  scopeClipboard(
    'general.scopeClipboard',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit6, ctrl: true),
  ),
  scopeWindows(
    'general.scopeWindows',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit7, ctrl: true),
  ),
  scopeCharacters(
    'general.scopeCharacters',
    .general,
    LauncherShortcut(LogicalKeyboardKey.digit8, ctrl: true),
  ),

  // Apps
  appsNewWindow(
    'apps.newWindow',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  appsExpand(
    'apps.expand',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.arrowRight, ctrl: true),
  ),
  appsCollapse(
    'apps.collapse',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.arrowLeft, ctrl: true),
  ),
  appsOpenOnWorkspace(
    'apps.openOnWorkspace',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyO, ctrl: true),
  ),
  appsPin(
    'apps.pin',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
  ),
  appsCopyCommand(
    'apps.copyCommand',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyC, ctrl: true),
  ),
  appsEditEntry(
    'apps.editEntry',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyE, ctrl: true),
  ),
  appsPackageInfo(
    'apps.packageInfo',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyI, ctrl: true),
  ),
  appsQuitWindows(
    'apps.quitWindows',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyQ, ctrl: true),
  ),
  appsShowHidden(
    'apps.showHidden',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.keyH, ctrl: true),
  ),
  appsHide(
    'apps.hide',
    .apps,
    LauncherShortcut(LogicalKeyboardKey.delete, shift: true),
  ),

  // Files
  filesToggleHidden(
    'files.toggleHidden',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyH, ctrl: true),
  ),
  filesTogglePreview(
    'files.togglePreview',
    .files,
    LauncherShortcut(LogicalKeyboardKey.space, ctrl: true),
  ),
  filesOpenWith(
    'files.openWith',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyO, ctrl: true),
  ),
  filesOpenInEditor(
    'files.openInEditor',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyE, ctrl: true),
  ),
  filesReveal(
    'files.reveal',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyR, ctrl: true),
  ),
  filesOpenTerminal(
    'files.openTerminal',
    .files,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  filesRunInTerminal(
    'files.runInTerminal',
    .files,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true, shift: true),
  ),
  filesCopyPath(
    'files.copyPath',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyC, ctrl: true),
  ),
  filesCopyFile(
    'files.copyFile',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyC, ctrl: true, shift: true),
  ),
  filesRename('files.rename', .files, LauncherShortcut(LogicalKeyboardKey.f2)),
  filesPin(
    'files.pin',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
  ),
  filesForgetRecent(
    'files.forgetRecent',
    .files,
    LauncherShortcut(LogicalKeyboardKey.delete, shift: true),
  ),
  filesMoveToTrash(
    'files.moveToTrash',
    .files,
    LauncherShortcut(LogicalKeyboardKey.delete, ctrl: true),
  ),
  filesUndo(
    'files.undo',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyZ, ctrl: true),
  ),
  filesParentDirectory(
    'files.parentDirectory',
    .files,
    LauncherShortcut(LogicalKeyboardKey.keyW, ctrl: true),
  ),

  // Web
  webSearchInstead(
    'web.searchInstead',
    .web,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  webOpenPrivate(
    'web.openPrivate',
    .web,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true, shift: true),
  ),
  webOpenInBrowser(
    'web.openInBrowser',
    .web,
    LauncherShortcut(LogicalKeyboardKey.keyO, ctrl: true),
  ),
  webCopyUrl(
    'web.copyUrl',
    .web,
    LauncherShortcut(LogicalKeyboardKey.keyC, ctrl: true),
  ),
  webCopyMarkdown(
    'web.copyMarkdown',
    .web,
    LauncherShortcut(LogicalKeyboardKey.keyM, ctrl: true),
  ),
  webPin(
    'web.pin',
    .web,
    LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
  ),
  webForgetPage(
    'web.forgetPage',
    .web,
    LauncherShortcut(LogicalKeyboardKey.delete, shift: true),
  ),
  webForgetSite(
    'web.forgetSite',
    .web,
    LauncherShortcut(LogicalKeyboardKey.delete, ctrl: true, shift: true),
  ),
  webShowEngines(
    'web.showEngines',
    .web,
    LauncherShortcut(LogicalKeyboardKey.f1),
  ),

  // Calculator
  calculatorCopyExpression(
    'calculator.copyExpression',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  calculatorPasteResult(
    'calculator.pasteResult',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.enter, alt: true),
  ),
  calculatorSaveVariable(
    'calculator.saveVariable',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.keyS, ctrl: true),
  ),
  calculatorCycleReading(
    'calculator.cycleReading',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.keyI, ctrl: true),
  ),
  calculatorCycleBitWidth(
    'calculator.cycleBitWidth',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.keyB, ctrl: true),
  ),
  calculatorRefreshRates(
    'calculator.refreshRates',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.keyR, ctrl: true),
  ),
  calculatorPinHistory(
    'calculator.pinHistory',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
  ),
  calculatorDeleteHistory(
    'calculator.deleteHistory',
    .calculator,
    LauncherShortcut(LogicalKeyboardKey.delete, shift: true),
  ),

  // Clipboard
  clipboardSecondaryAction(
    'clipboard.secondaryAction',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  clipboardEdit(
    'clipboard.edit',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.keyE, ctrl: true),
  ),
  clipboardRevealFiles(
    'clipboard.revealFiles',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.keyO, ctrl: true),
  ),
  clipboardCopyOnly(
    'clipboard.copyOnly',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.keyC, ctrl: true),
  ),
  clipboardPin(
    'clipboard.pin',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
  ),
  clipboardDelete(
    'clipboard.delete',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.delete, shift: true),
  ),
  clipboardRevealHidden(
    'clipboard.revealHidden',
    .clipboard,
    LauncherShortcut(LogicalKeyboardKey.space, ctrl: true),
  ),

  // Windows
  windowsMoveHere(
    'windows.moveHere',
    .windows,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),

  // Characters
  charactersCopyAndPaste(
    'characters.copyAndPaste',
    .characters,
    LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true),
  ),
  charactersVariants(
    'characters.variants',
    .characters,
    LauncherShortcut(LogicalKeyboardKey.arrowRight, ctrl: true),
  );

  const ShortcutAction(this.id, this.group, this.defaultBinding);

  final String id;
  final ShortcutGroup group;
  final LauncherShortcut defaultBinding;

  static final Map<String, ShortcutAction> byId = {
    for (final action in ShortcutAction.values) action.id: action,
  };

  static List<ShortcutAction> inGroup(ShortcutGroup group) => [
    for (final action in ShortcutAction.values)
      if (action.group == group) action,
  ];

  String get title => switch (this) {
    .nextScope => l10n.shortcutNextScope,
    .previousScope => l10n.shortcutPreviousScope,
    .openSettings => l10n.shortcutOpenSettings,
    .openActions => l10n.shortcutOpenActions,
    .cycleFilter => l10n.shortcutCycleFilter,
    .previousFilter => l10n.shortcutPreviousFilter,
    .searchFileContents => l10n.shortcutSearchFileContents,
    .scopeAll => l10n.shortcutScopeAll,
    .scopeApps => l10n.shortcutScopeApps,
    .scopeFiles => l10n.shortcutScopeFiles,
    .scopeWeb => l10n.shortcutScopeWeb,
    .scopeCalculator => l10n.shortcutScopeCalculator,
    .scopeClipboard => l10n.shortcutScopeClipboard,
    .scopeWindows => l10n.shortcutScopeWindows,
    .scopeCharacters => l10n.shortcutScopeCharacters,
    .appsNewWindow => l10n.shortcutAppsNewWindow,
    .appsExpand => l10n.shortcutAppsExpand,
    .appsCollapse => l10n.shortcutAppsCollapse,
    .appsOpenOnWorkspace => l10n.shortcutAppsOpenOnWorkspace,
    .appsPin => l10n.shortcutAppsPin,
    .appsCopyCommand => l10n.shortcutAppsCopyCommand,
    .appsEditEntry => l10n.shortcutAppsEditEntry,
    .appsPackageInfo => l10n.shortcutAppsPackageInfo,
    .appsQuitWindows => l10n.shortcutAppsQuitWindows,
    .appsShowHidden => l10n.shortcutAppsShowHidden,
    .appsHide => l10n.shortcutAppsHide,
    .filesToggleHidden => l10n.shortcutFilesToggleHidden,
    .filesTogglePreview => l10n.shortcutFilesTogglePreview,
    .filesOpenWith => l10n.shortcutFilesOpenWith,
    .filesOpenInEditor => l10n.shortcutFilesOpenInEditor,
    .filesReveal => l10n.shortcutFilesReveal,
    .filesOpenTerminal => l10n.shortcutFilesOpenTerminal,
    .filesRunInTerminal => l10n.shortcutFilesRunInTerminal,
    .filesCopyPath => l10n.shortcutFilesCopyPath,
    .filesCopyFile => l10n.shortcutFilesCopyFile,
    .filesRename => l10n.shortcutFilesRename,
    .filesPin => l10n.shortcutFilesPin,
    .filesForgetRecent => l10n.shortcutFilesForgetRecent,
    .filesMoveToTrash => l10n.shortcutFilesMoveToTrash,
    .filesUndo => l10n.shortcutFilesUndo,
    .filesParentDirectory => l10n.shortcutFilesParentDirectory,
    .webSearchInstead => l10n.shortcutWebSearchInstead,
    .webOpenPrivate => l10n.shortcutWebOpenPrivate,
    .webOpenInBrowser => l10n.shortcutWebOpenInBrowser,
    .webCopyUrl => l10n.shortcutWebCopyUrl,
    .webCopyMarkdown => l10n.shortcutWebCopyMarkdown,
    .webPin => l10n.shortcutWebPin,
    .webForgetPage => l10n.shortcutWebForgetPage,
    .webForgetSite => l10n.shortcutWebForgetSite,
    .webShowEngines => l10n.shortcutWebShowEngines,
    .calculatorCopyExpression => l10n.shortcutCalcCopyExpression,
    .calculatorPasteResult => l10n.shortcutCalcPasteResult,
    .calculatorSaveVariable => l10n.shortcutCalcSaveVariable,
    .calculatorCycleReading => l10n.shortcutCalcCycleReading,
    .calculatorCycleBitWidth => l10n.shortcutCalcCycleBitWidth,
    .calculatorRefreshRates => l10n.shortcutCalcRefreshRates,
    .calculatorPinHistory => l10n.shortcutCalcPinHistory,
    .calculatorDeleteHistory => l10n.shortcutCalcDeleteHistory,
    .clipboardSecondaryAction => l10n.shortcutClipSecondary,
    .clipboardEdit => l10n.shortcutClipEdit,
    .clipboardRevealFiles => l10n.shortcutClipRevealFiles,
    .clipboardCopyOnly => l10n.shortcutClipCopyOnly,
    .clipboardPin => l10n.shortcutClipPin,
    .clipboardDelete => l10n.shortcutClipDelete,
    .clipboardRevealHidden => l10n.shortcutClipRevealHidden,
    .windowsMoveHere => l10n.shortcutWinMoveHere,
    .charactersCopyAndPaste => l10n.shortcutCharCopyAndPaste,
    .charactersVariants => l10n.shortcutCharVariants,
  };

  String? get description => switch (this) {
    .nextScope => l10n.shortcutNextScopeDesc,
    .previousScope => l10n.shortcutPreviousScopeDesc,
    .openSettings => l10n.shortcutOpenSettingsDesc,
    .openActions => l10n.shortcutOpenActionsDesc,
    .cycleFilter => l10n.shortcutCycleFilterDesc,
    .previousFilter => l10n.shortcutPreviousFilterDesc,
    .searchFileContents => l10n.shortcutSearchFileContentsDesc,
    _ => null,
  };
}

/// Resolved set of in-app keyboard shortcuts (defaults + sparse overrides).
class LauncherShortcuts {
  const LauncherShortcuts._(this._overrides);

  const LauncherShortcuts.defaults() : _overrides = const {};

  final Map<ShortcutAction, LauncherShortcut?> _overrides;

  /// Effective binding for [action], or null if explicitly unbound.
  LauncherShortcut? bindingOf(ShortcutAction action) =>
      _overrides.containsKey(action)
      ? _overrides[action]
      : action.defaultBinding;

  /// Keycaps for [action], or empty if unbound.
  List<String> keycapsOf(ShortcutAction action) =>
      bindingOf(action)?.keycaps ?? const [];

  bool isCustomized(ShortcutAction action) => _overrides.containsKey(action);

  bool get hasCustomizations => _overrides.isNotEmpty;

  bool matches(
    ShortcutAction action,
    LogicalKeyboardKey key, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    bool meta = false,
  }) =>
      bindingOf(
        action,
      )?.matchesPressed(key, ctrl: ctrl, shift: shift, alt: alt, meta: meta) ??
      false;

  static ShortcutAction? scopeActionFor(LauncherScope scope) => switch (scope) {
    .all => .scopeAll,
    .apps => .scopeApps,
    .files => .scopeFiles,
    .web => .scopeWeb,
    .calculator => .scopeCalculator,
    .clipboard => .scopeClipboard,
    .windows => .scopeWindows,
    .emoji => .scopeCharacters,
    .actions => null,
  };

  List<String> scopeKeycaps(LauncherScope scope) {
    final action = scopeActionFor(scope);
    return action == null ? const [] : keycapsOf(action);
  }

  /// Returns the scope targeted by a scope-switch shortcut, if any.
  LauncherScope? matchingScope(
    LogicalKeyboardKey key, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    bool meta = false,
  }) {
    for (final scope in LauncherScope.values) {
      final action = scopeActionFor(scope);
      if (action != null &&
          matches(
            action,
            key,
            ctrl: ctrl,
            shift: shift,
            alt: alt,
            meta: meta,
          )) {
        return scope;
      }
    }
    return null;
  }

  /// Actions that would conflict with assigning [candidate] to [target].
  List<ShortcutAction> conflictsFor(
    ShortcutAction target,
    LauncherShortcut candidate,
  ) => [
    for (final other in ShortcutAction.values)
      if (other != target &&
          (other.group == target.group ||
              other.group == .general ||
              target.group == .general) &&
          bindingOf(other) == candidate)
        other,
  ];

  /// Returns a copy with [action] bound to [binding] (or unbound if null).
  /// When [clearConflicts] is true, conflicting actions are unbound.
  LauncherShortcuts withBinding(
    ShortcutAction action,
    LauncherShortcut? binding, {
    bool clearConflicts = false,
  }) {
    final next = Map<ShortcutAction, LauncherShortcut?>.from(_overrides);
    if (clearConflicts && binding != null) {
      for (final conflict in conflictsFor(action, binding)) {
        next[conflict] = null;
      }
    }
    if (binding == action.defaultBinding) {
      next.remove(action);
    } else {
      next[action] = binding;
    }
    return LauncherShortcuts._(Map.unmodifiable(next));
  }

  /// Resets [action] to its default binding, optionally clearing any conflict.
  LauncherShortcuts resetAction(
    ShortcutAction action, {
    bool clearConflicts = true,
  }) => withBinding(
    action,
    action.defaultBinding,
    clearConflicts: clearConflicts,
  );

  /// Sparse JSON map persisted in Remya Core (`action.id` -> canonical string or `""`).
  Map<String, String> toJson() => {
    for (final entry in _overrides.entries)
      entry.key.id: entry.value?.serialize() ?? '',
  };

  /// Parses persisted overrides safely, skipping unknown IDs or invalid bindings.
  factory LauncherShortcuts.fromJson(Object? raw) {
    if (raw is! Map) return const LauncherShortcuts.defaults();
    final overrides = <ShortcutAction, LauncherShortcut?>{};
    for (final entry in raw.entries) {
      final action = ShortcutAction.byId[entry.key.toString()];
      if (action == null) continue;
      final value = entry.value;
      if (value is! String) continue;
      if (value.isEmpty) {
        overrides[action] = null;
        continue;
      }
      final parsed = LauncherShortcut.parse(value);
      if (parsed == null || parsed.validationError() != null) continue;
      if (parsed != action.defaultBinding) overrides[action] = parsed;
    }
    return LauncherShortcuts._(Map.unmodifiable(overrides));
  }

  @override
  bool operator ==(Object other) {
    if (other is! LauncherShortcuts ||
        other._overrides.length != _overrides.length) {
      return false;
    }
    for (final entry in _overrides.entries) {
      if (!other._overrides.containsKey(entry.key) ||
          other._overrides[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    _overrides.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}
