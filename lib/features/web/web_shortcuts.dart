import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shortcuts/launcher_shortcuts.dart';
import 'web_client.dart';
import 'web_results.dart';
import 'web_search_controller.dart';

LauncherShortcuts _defaultWebShortcuts() => const LauncherShortcuts.defaults();

class WebShortcuts {
  const WebShortcuts({
    required this.web,
    required this.search,
    required this.changeSearch,
    required this.showEngines,
    this.shortcuts = _defaultWebShortcuts,
  });

  final WebSearchController web;
  final TextEditingController search;
  final void Function(String query, WebEngine? engine) changeSearch;
  final VoidCallback showEngines;
  final LauncherShortcuts Function() shortcuts;
  static const _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
  ];

  bool get _atEnd =>
      search.selection.isCollapsed &&
      search.selection.extentOffset == search.text.length &&
      search.value.composing.isCollapsed;

  KeyEventResult handle(KeyEvent event, {required bool compact}) {
    if (event is KeyUpEvent || !search.value.composing.isCollapsed) {
      return .ignored;
    }
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed;
    final alt = keys.isAltPressed;
    final shift = keys.isShiftPressed;
    final meta =
        keys.isMetaPressed ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.superKey);
    final s = shortcuts();
    final choice = web.selected;
    if (!ctrl &&
        !alt &&
        !shift &&
        !meta &&
        (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp)) {
      web.move(key == LogicalKeyboardKey.arrowDown ? 1 : -1);
      return .handled;
    }
    if (event is! KeyDownEvent) return .ignored;

    if (!compact &&
        key == LogicalKeyboardKey.backspace &&
        !ctrl &&
        !alt &&
        !meta &&
        search.text.isEmpty &&
        web.engine != null) {
      changeSearch('', null);
      return .handled;
    }
    if (!compact &&
        search.text.isEmpty &&
        web.engine == null &&
        ((!ctrl && !alt && !meta && event.character == '?') ||
            s.matches(
              .webShowEngines,
              key,
              ctrl: ctrl,
              shift: shift,
              alt: alt,
              meta: meta,
            ))) {
      showEngines();
      return .handled;
    }
    if (!ctrl &&
        !alt &&
        !shift &&
        !meta &&
        key == LogicalKeyboardKey.arrowRight &&
        _atEnd) {
      if (web.completionSuffix(search.text) case final suffix?) {
        changeSearch('${search.text}$suffix', web.engine);
        return .handled;
      }
    }
    if (!ctrl && !alt && !meta && key == LogicalKeyboardKey.tab && _atEnd) {
      final engine = web.engine;
      if (!compact && engine != null && web.engines.length > 1) {
        final index = web.engines.indexWhere(
          (item) => item.engineId == engine.engineId,
        );
        changeSearch(
          search.text,
          web.engines[(index + (shift ? -1 : 1)) % web.engines.length],
        );
        return .handled;
      }
      if (!shift &&
          choice?.isDirect == true &&
          web.completionSuffix(search.text) == null) {
        searchSite(choice!);
        return .handled;
      }
    }
    if (!compact && alt && !ctrl && !shift && !meta) {
      final index = _digits.indexOf(key);
      final layout = web.layout;
      final quick = web.engine == null ? layout.frequent : layout.otherEngines;
      if (index >= 0 && index < quick.length) {
        unawaited(web.open(quick[index]));
        return .handled;
      }
    }
    if (s.matches(
      .webSearchInstead,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      final target = web.searchInstead;
      if (target == null) return .ignored;
      unawaited(web.open(target));
      return .handled;
    }
    if (s.matches(
      .webOpenPrivate,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (choice == null) return .ignored;
      unawaited(web.run(choice, 'open.private'));
      return .handled;
    }
    if (!ctrl &&
        !alt &&
        !shift &&
        !meta &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      if (choice == null) return .ignored;
      unawaited(web.open(choice));
      return .handled;
    }
    if (choice == null || choice.isSearch) return .ignored;
    if (s.matches(
      .openActions,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      unawaited(web.openMenu(choice));
      return .handled;
    }
    String? action;
    if (s.matches(
      .webCopyUrl,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      final yields =
          s.bindingOf(.webCopyUrl)?.isCopySelectionShortcut == true &&
          !search.selection.isCollapsed;
      if (!yields) action = 'copy.url';
    } else if (s.matches(
      .webCopyMarkdown,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'copy.markdown';
    } else if (choice.entryId != null &&
        s.matches(
          .webPin,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'pin.local';
    } else if (choice.entryId != null &&
        s.matches(
          .webForgetSite,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'forget.localSite';
    } else if (choice.entryId != null &&
        s.matches(
          .webForgetPage,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'forget.localPage';
    }
    if (action != null) {
      unawaited(web.run(choice, action));
      return .handled;
    }
    return .ignored;
  }

  KeyEventResult handleMenu(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed;
    final shift = keys.isShiftPressed;
    final alt = keys.isAltPressed;
    final meta =
        keys.isMetaPressed ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.superKey);
    final s = shortcuts();
    if (key == LogicalKeyboardKey.escape ||
        s.matches(
          .openActions,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      web.closeMenu();
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      web.moveMenu(key == LogicalKeyboardKey.arrowDown ? 1 : -1);
      return .handled;
    }
    if (event is! KeyDownEvent) return .ignored;
    final actions = web.menuActions;
    final isBareEnter =
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !ctrl &&
        !shift &&
        !alt &&
        !meta;
    String? action;
    if (isBareEnter) {
      action = actions.elementAtOrNull(web.menuIndex)?.action;
    } else if (s.matches(
      .webOpenPrivate,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'open.private';
    } else if (s.matches(
      .webCopyUrl,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      final yields =
          s.bindingOf(.webCopyUrl)?.isCopySelectionShortcut == true &&
          !web.menuFilter.selection.isCollapsed;
      if (!yields) action = 'copy.url';
    } else if (s.matches(
      .webCopyMarkdown,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'copy.markdown';
    } else if (s.matches(
      .webOpenInBrowser,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'open.browser';
    } else if (s.matches(
      .webPin,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'pin.local';
    } else if (key == LogicalKeyboardKey.tab &&
        !ctrl &&
        !shift &&
        !alt &&
        !meta) {
      action = 'search.site';
    } else if (s.matches(
      .webForgetSite,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'forget.localSite';
    } else if (s.matches(
      .webForgetPage,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'forget.localPage';
    }
    if (action == null) return .ignored;
    final match = isBareEnter
        ? actions.elementAtOrNull(web.menuIndex)
        : actions
              .where((item) => item.action == action && item.enabled)
              .firstOrNull;
    if (match?.enabled == true) runMenu(match!);
    return .handled;
  }

  void runMenu(WebAction action) {
    final choice = web.menuChoice;
    if (choice == null || !action.enabled) return;
    if (action.action == 'search.site') {
      searchSite(choice);
    } else {
      unawaited(web.run(choice, action.action, browserId: action.browserId));
    }
  }

  void searchSite(WebChoice choice) {
    final host = choice.hostname;
    if (host.isEmpty) return;
    final engine = web.engines
        .where(
          (item) =>
              item.hostname == host ||
              (item.hostname.isNotEmpty && host.endsWith('.${item.hostname}')),
        )
        .firstOrNull;
    changeSearch(engine == null ? 'site:$host ' : '', engine);
  }
}
