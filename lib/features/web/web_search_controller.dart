import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';
import '../launcher/launcher_details.dart';
import '../launcher/launcher_panel.dart';
import '../launcher/markdown_link.dart';
import '../shortcuts/launcher_shortcuts.dart';
import 'web_client.dart';
import 'web_results.dart';

class WebSearchController extends ChangeNotifier {
  WebSearchController({
    required this.client,
    required this.onClose,
    required this.onCopy,
    required this.onSearchFocus,
    required this.confirmForget,
  });

  final WebClient? client;
  final Future<void> Function() onClose;
  final Future<void> Function(String text) onCopy;
  final VoidCallback onSearchFocus;
  final Future<bool> Function(WebChoice choice, bool site) confirmForget;
  final menuFocus = FocusNode();
  final menuFilter = TextEditingController();

  List<WebEngine> engines = const [];
  WebEngine? engine;
  WebSearchResult? result;
  WebChoice? menuChoice;
  List<WebAction> _actions = const [];
  String query = '';
  String? selectedKey, error, status;
  bool _active = false, _compact = false, _disposed = false, _busy = false;
  bool loading = false;
  int menuIndex = 0;
  int _revision = 0, _menuRevision = 0;
  Timer? _timer;
  Future<void>? _engineLoad;
  Future<void> _iconQueue = Future.value();

  bool get available => client?.available ?? false;
  WebResultLayout get layout => WebResultLayout(
    result,
    query: query,
    engine: engine,
    engines: engines,
    compact: _compact,
  );
  WebChoice? get selected =>
      layout.choices.where((choice) => choice.key == selectedKey).firstOrNull ??
      layout.choices.firstOrNull;

  Future<void> loadEngines() => _engineLoad ??= _loadEngines();

  Future<void> _loadEngines() async {
    if (!available) return;
    try {
      final value = await client!.engines();
      if (_disposed) return;
      engines = value;
      notifyListeners();
    } on Object {
      _engineLoad = null;
    }
  }

  WebEngine? keyword(String text) {
    final match = RegExp(r'^([a-zA-Z]+) ').firstMatch(text);
    if (match == null) return null;
    return engines
        .where((item) => item.keyword == match[1]!.toLowerCase())
        .firstOrNull;
  }

  void update(
    LauncherScope scope,
    String text, {
    WebEngine? engine,
    bool immediate = false,
  }) {
    if (!available) return;
    final compact = scope == .all;
    final active = scope == .web || (compact && text.trim().isNotEmpty);
    if (!immediate &&
        active == _active &&
        compact == _compact &&
        text == query &&
        engine == this.engine) {
      return;
    }
    _timer?.cancel();
    closeMenu(refocus: false);
    final revision = ++_revision;
    _active = active;
    _compact = compact;
    query = text;
    this.engine = scope == .web ? engine : null;
    result = null;
    selectedKey = error = status = null;
    loading = active;
    notifyListeners();
    if (active) {
      unawaited(loadEngines());
      _timer = Timer(
        immediate ? Duration.zero : const Duration(milliseconds: 70),
        () => _search(revision),
      );
    }
  }

  Future<void> _search(int revision) async {
    try {
      final value = await client!.search(
        query,
        engineId: engine?.engineId,
        limit: _compact ? 12 : 24,
      );
      if (_disposed || revision != _revision) return;
      result = value;
      loading = false;
      error = null;
      notifyListeners();
      if (value.stale) {
        _timer = Timer(
          const Duration(milliseconds: 350),
          () => _search(revision),
        );
      }
    } on Object catch (failure) {
      if (_disposed || revision != _revision) return;
      loading = false;
      error = failure is WebException
          ? failure.message
          : l10n.webSearchIsUnavailable;
      notifyListeners();
    }
  }

  void retry() {
    if (!_active) return;
    _timer?.cancel();
    error = null;
    loading = true;
    notifyListeners();
    unawaited(_search(++_revision));
  }

  String? completionSuffix(String text) {
    final completion = result?.input.completion?.suggestedUrl;
    if (completion == null || text != query || text.isEmpty) return null;
    final display = text.contains('://')
        ? completion
        : completion.replaceFirst(RegExp(r'^https?://'), '');
    if (display.length <= text.length ||
        !display.toLowerCase().startsWith(text.toLowerCase())) {
      return null;
    }
    return display.substring(text.length);
  }

  void select(WebChoice choice) {
    if (selectedKey == choice.key) return;
    selectedKey = choice.key;
    notifyListeners();
  }

  bool move(int delta) {
    final choices = layout.choices;
    final current = selected;
    final index = choices.indexWhere((item) => item.key == current?.key);
    if (index < 0 || index + delta < 0 || index + delta >= choices.length) {
      return false;
    }
    select(choices[index + delta]);
    return true;
  }

  Future<Uint8List?> favicon(WebChoice choice) {
    if (choice.profileIds.isEmpty) return Future.value();
    final revision = _revision;
    // Keep only one icon request ahead of keyboard searches on the sidecar pipe.
    final next = _iconQueue.then((_) async {
      for (final id in choice.profileIds) {
        if (_disposed || revision != _revision) return null;
        try {
          final bytes = await client?.favicon(choice.url, profileId: id);
          if (bytes != null) return revision == _revision ? bytes : null;
        } on Object {
          // Another enabled source may have an icon for this URL.
        }
      }
      return null;
    });
    _iconQueue = next.then((_) {});
    return next;
  }

  WebChoice? get searchInstead =>
      layout.choices.where((c) => c.isSearch).firstOrNull;

  Future<void> open(WebChoice choice) =>
      run(choice, choice.isSearch ? 'search' : 'open.default');

  Future<void> openSettings() async {
    try {
      await Process.start(Platform.resolvedExecutable, [
        '--settings',
        'web',
      ], mode: .detached);
      await onClose();
    } on Object {
      if (!_disposed) {
        status = l10n.couldNotOpenWebSettings;
        notifyListeners();
      }
    }
  }

  Future<void> openMenu(WebChoice choice) async {
    if (choice.isSearch) return;
    final revision = ++_menuRevision;
    menuChoice = choice;
    menuIndex = 0;
    menuFilter.clear();
    _actions = [
      WebAction(action: 'open.default', label: l10n.open, enabled: true),
      WebAction(action: 'copy.url', label: l10n.copyUrl, enabled: true),
    ];
    notifyListeners();
    menuFocus.requestFocus();
    try {
      final id = choice.entryId;
      final actions = id != null
          ? await client!.actions(id)
          : await _directActions();
      if (_disposed || revision != _menuRevision) return;
      if (actions.isNotEmpty) _actions = actions;
      notifyListeners();
    } on Object {
      // Opening and copying are still available when action discovery fails.
    }
  }

  Future<List<WebAction>> _directActions() async {
    final capabilities = await client!.capabilities();
    return [
      WebAction(action: 'open.default', label: l10n.open),
      WebAction(
        action: 'open.private',
        label: l10n.openInPrivateWindow,
        enabled: capabilities.defaultPrivate,
      ),
      for (final browser in capabilities.browsers)
        if (browser.canOpen)
          WebAction(
            action: 'open.browser',
            label: l10n.openInBrowserNamed(browser: browser.label),
            browserId: browser.browserId,
          ),
      WebAction(action: 'copy.url', label: l10n.copyUrl),
      WebAction(action: 'search.site', label: l10n.searchThisSite),
    ];
  }

  void closeMenu({bool refocus = true}) {
    if (menuChoice == null) return;
    _menuRevision++;
    menuChoice = null;
    _actions = const [];
    if (refocus) onSearchFocus();
    notifyListeners();
  }

  Iterable<WebAction> get _allActions sync* {
    for (final action in _actions) {
      yield action;
      if (action.action == 'copy.url') {
        yield WebAction(
          action: 'copy.markdown',
          label: l10n.copyAsMarkdownLink,
          enabled: true,
        );
      }
    }
  }

  List<WebAction> get menuActions {
    final filter = menuFilter.text.toLowerCase();
    return _allActions
        .where((action) => action.label.toLowerCase().contains(filter))
        .toList(growable: false);
  }

  void filterMenu() {
    menuIndex = 0;
    notifyListeners();
  }

  void moveMenu(int delta) {
    final actions = menuActions;
    if (actions.isEmpty) return;
    final start = menuIndex.clamp(0, actions.length - 1);
    for (var i = start + delta; i >= 0 && i < actions.length; i += delta) {
      if (!actions[i].enabled) continue;
      menuIndex = i;
      notifyListeners();
      return;
    }
  }

  Future<void> run(WebChoice choice, String action, {String? browserId}) async {
    if (_busy || _disposed) return;
    _busy = true;
    closeMenu();
    status = null;
    notifyListeners();
    try {
      if (action == 'copy.url' || action == 'copy.markdown') {
        final text = action == 'copy.url'
            ? choice.url
            : markdownLink(choice.title, choice.url);
        await onCopy(text);
        return;
      }

      final localHide =
          action == 'forget.localPage' || action == 'forget.localSite';
      if (localHide &&
          !await confirmForget(choice, action == 'forget.localSite')) {
        return;
      }
      if (_disposed) return;
      await client!.perform(
        action,
        entryId: choice.entryId,
        url: choice.entryId == null ? choice.url : null,
        engineId: choice.engineId,
        browserId: browserId,
        query: action == 'open.default' || action == 'open.browser'
            ? query.trim()
            : null,
      );
      if (_disposed) return;
      if (localHide || action == 'pin.local') {
        status = localHide ? l10n.hiddenFromLauncher : l10n.updatedPinnedSites;
        retry();
      } else {
        await onClose();
      }
    } on Object catch (failure) {
      status = failure is WebException
          ? failure.message
          : l10n.couldNotCompleteTheWebAction;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    menuFilter.dispose();
    menuFocus.dispose();
    unawaited(client?.close());
    super.dispose();
  }
}

List<String> webActionKeys(
  String action, {
  LauncherShortcuts shortcuts = const LauncherShortcuts.defaults(),
}) => switch (action) {
  'open.default' => const ['↵'],
  'open.private' => shortcuts.keycapsOf(.webOpenPrivate),
  'open.browser' => shortcuts.keycapsOf(.webOpenInBrowser),
  'copy.url' => shortcuts.keycapsOf(.webCopyUrl),
  'copy.markdown' => shortcuts.keycapsOf(.webCopyMarkdown),
  'search.site' => const ['Tab'],
  'bookmark.browser' => const ['Ctrl', 'B'],
  'pin.local' => shortcuts.keycapsOf(.webPin),
  'forget.localPage' => shortcuts.keycapsOf(.webForgetPage),
  'forget.localSite' => shortcuts.keycapsOf(.webForgetSite),
  _ => const [],
};

class WebActionsMenu extends StatelessWidget {
  const WebActionsMenu(
    this.controller, {
    required this.onKey,
    required this.onAction,
    this.shortcuts = const LauncherShortcuts.defaults(),
    super.key,
  });

  final WebSearchController controller;
  final FocusOnKeyEventCallback onKey;
  final ValueChanged<WebAction> onAction;
  final LauncherShortcuts shortcuts;

  @override
  Widget build(BuildContext context) {
    final choice = controller.menuChoice!;
    final actions = controller.menuActions;
    return Focus(
      onKeyEvent: onKey,
      child: LauncherActionsMenu(
        title: choice.title,
        filter: TextField(
          focusNode: controller.menuFocus,
          controller: controller.menuFilter,
          showCursor: controller.menuFilter.text.isNotEmpty,
          onChanged: (_) => controller.filterMenu(),
          decoration: InputDecoration(
            hintText: choice.title,
            border: .none,
            isCollapsed: true,
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        actions: [
          for (final action in actions)
            LauncherAction(
              action.enabled
                  ? action.label
                  : l10n.actionUnavailable(action: action.label),
              switch (action.action) {
                'open.private' => .lock,
                'open.browser' => .swap,
                'copy.url' => .copy,
                'copy.markdown' => .text,
                'search.site' => .search,
                'bookmark.browser' => .bookmark,
                'pin.local' => .star,
                'forget.localPage' || 'forget.localSite' => .trash,
                _ => .openNew,
              },
              webActionKeys(action.action, shortcuts: shortcuts),
              destructive: action.action.startsWith('forget.'),
              onPressed: action.enabled ? () => onAction(action) : null,
            ),
        ],
        selectedIndex: controller.menuIndex,
      ),
    );
  }
}

LauncherFooter webFooter(
  WebSearchController web, {
  required bool singleLine,
  LauncherShortcuts shortcuts = const LauncherShortcuts.defaults(),
}) {
  final searchInstead = shortcuts.keycapsOf(.webSearchInstead);
  final copyUrl = shortcuts.keycapsOf(.webCopyUrl);
  final actions = shortcuts.keycapsOf(.openActions);
  return LauncherFooter(
    singleLine: singleLine,
    leading: web.menuChoice != null
        ? [
            RemyaKeyHint(const ['↑', '↓'], label: l10n.choose),
            RemyaKeyHint(const ['↵'], label: l10n.runAction),
            RemyaKeyHint(const ['Esc'], label: l10n.backToResults),
          ]
        : [
            if (web.completionSuffix(web.query) != null)
              RemyaKeyHint(const ['→'], label: l10n.accept),
            if (web.query.isEmpty && web.engine == null)
              RemyaKeyHint(const ['↑', '↓'], label: l10n.navigate),
            if (web.selected != null)
              RemyaKeyHint(const [
                '↵',
              ], label: web.selected!.isSearch ? l10n.search : l10n.open),
            if (web.engine != null)
              RemyaKeyHint(const ['Tab'], label: l10n.nextEngine)
            else if (web.searchInstead != null && searchInstead.isNotEmpty)
              RemyaKeyHint(searchInstead, label: l10n.searchInstead),
            if (web.selected case final choice?
                when !choice.isSearch && copyUrl.isNotEmpty)
              RemyaKeyHint(copyUrl, label: l10n.copyUrl),
          ],
    trailing: [
      if (web.menuChoice == null &&
          web.selected?.isSearch == false &&
          actions.isNotEmpty)
        RemyaKeyHint(actions, label: l10n.actions)
      else if (web.menuChoice == null &&
          web.query.isEmpty &&
          web.engine == null)
        RemyaKeyHint(const ['?'], label: l10n.engineKeywords),
    ],
  );
}
