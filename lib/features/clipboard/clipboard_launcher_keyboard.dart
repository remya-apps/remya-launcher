part of 'clipboard_launcher.dart';

extension _LauncherKeyboard on _ClipboardLauncherState {
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrl = keys.isControlPressed;
    final shift = keys.isShiftPressed;
    final alt = keys.isAltPressed;
    final meta =
        keys.isMetaPressed ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.superKey);
    final s = _shortcuts;

    if (_revealing &&
        !(s.bindingOf(.clipboardRevealHidden)?.isHeld(keys) ?? false)) {
      _maskSecret();
    }
    if (_web.menuChoice != null) return .ignored;
    if (_emojiComposing &&
        (_inEmoji || (_scope == .all && _search.text.startsWith(':')))) {
      return .ignored;
    }
    if (event is KeyDownEvent) {
      final scope = s.matchingScope(
        key,
        ctrl: ctrl,
        shift: shift,
        alt: alt,
        meta: meta,
      );
      if (scope != null && _activeScopes.contains(scope)) {
        _setScope(scope);
        return .handled;
      }
      if (_allWithoutQuery &&
          s.matches(
            .openSettings,
            key,
            ctrl: ctrl,
            shift: shift,
            alt: alt,
            meta: meta,
          )) {
        unawaited(_openLauncherSettings());
        return .handled;
      }
      if (_scope == .all &&
          _files.available &&
          s.matches(
            .searchFileContents,
            key,
            ctrl: ctrl,
            shift: shift,
            alt: alt,
            meta: meta,
          )) {
        _setScope(.files, initialQuery: _search.text);
        _switchFilesContents();
        return .handled;
      }
      if (s.matches(
        .nextScope,
        key,
        ctrl: ctrl,
        shift: shift,
        alt: alt,
        meta: meta,
      )) {
        final scopes = _activeScopes;
        final index = scopes.indexOf(_scope);
        _setScope(scopes[(index + 1) % scopes.length]);
        return .handled;
      }
      if (s.matches(
        .previousScope,
        key,
        ctrl: ctrl,
        shift: shift,
        alt: alt,
        meta: meta,
      )) {
        final scopes = _activeScopes;
        final index = scopes.indexOf(_scope);
        _setScope(scopes[(index - 1) % scopes.length]);
        return .handled;
      }
    }
    if (_emojiComposing && _inFiles) return .ignored;
    if (_inFiles || _filesMenuEntry != null) {
      final handled = _onFilesKey(
        event,
        ctrl: ctrl,
        alt: alt,
        shift: shift,
        meta: meta,
      );
      if (handled == .handled || _filesMenuEntry != null) return handled;
    } else if (_all.active && _apps.menuApp == null) {
      final handled = _onAllKey(
        event,
        ctrl: ctrl,
        alt: alt,
        shift: shift,
        meta: meta,
      );
      if (handled == .handled) return handled;
    } else if (_scope == .all) {
      final handled = _onAllFilesKey(
        event,
        ctrl: ctrl,
        alt: alt,
        shift: shift,
        meta: meta,
      );
      if (handled == .handled) return handled;
    }
    if (_inWeb) {
      final handled = _webShortcuts.handle(event, compact: false);
      if (handled == .handled) return handled;
    }
    if (_inApps ||
        (_scope == .all &&
            !_filesActiveInAll &&
            (!_all.active ||
                _apps.menuApp != null ||
                _allChoice?.app != null))) {
      final handled = _apps.handleKey(
        event,
        _search,
        _searchChanged,
        tileColumns: _tileColumns,
      );
      if (handled == .handled) return handled;
    }
    if (_inWindows && _windows.handleKey(event) == .handled) return .handled;
    if (event is KeyUpEvent) return .ignored;

    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      if (_calculator.actionsOpen) {
        _closeCalculatorActions();
        return .handled;
      }
      if (_inCalculator && _calculator.shouldShowError) {
        _calculator.dismissError();
        return .handled;
      }
      if (_inFiles &&
          _search.text.isEmpty &&
          (_files.filters.isNotEmpty ||
              _files.contents ||
              _files.mode == .path)) {
        _files.filters.clear();
        if (_files.contents) _files.toggleContents();
        _files.clearBrowseDirectory();
        _changeFilesQuery('');
      } else if (_inWeb && _web.engine != null) {
        _setScope(.web, initialQuery: '');
      } else if (_search.text.isNotEmpty) {
        _search.clear();
        _searchChanged('');
      } else if (_inCalculator && _calculator.type != .auto) {
        _calculator.setType(.auto);
      } else if (_scope != .all) {
        _setScope(.all);
      } else {
        unawaited(_dismiss());
      }
      return .handled;
    }
    if (key == LogicalKeyboardKey.backspace &&
        _search.text.isEmpty &&
        _scope != .all &&
        (!_inEmoji || _searchFocus.hasPrimaryFocus) &&
        !ctrl &&
        !alt &&
        !meta &&
        event is KeyDownEvent) {
      if (_inCalculator && _calculator.type != .auto) {
        _calculator.setType(.auto);
      } else {
        _setScope(.all);
      }
      return .handled;
    }
    if (_scope == .all &&
        _calculator.hasInlineResult &&
        event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.tab && !ctrl && !alt && !shift && !meta) {
        _setScope(.calculator, initialQuery: _search.text);
        return .handled;
      }
      if ((key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.numpadEnter) &&
          !ctrl &&
          !alt &&
          !shift &&
          !meta) {
        unawaited(_copyCalculatorResult());
        return .handled;
      }
    }
    if (_inCalculator && event is KeyDownEvent) {
      return _onCalculatorKey(
        key,
        ctrl: ctrl,
        shift: shift,
        alt: alt,
        meta: meta,
      );
    }
    if (_inEmoji && _searchFocus.hasPrimaryFocus) {
      return _onEmojiKey(event, ctrl: ctrl, shift: shift, alt: alt, meta: meta);
    }
    if (_inActions && _showsClear && key == LogicalKeyboardKey.enter) {
      if (event is KeyDownEvent) unawaited(_clear());
      return .handled;
    }
    if (!_inClipboard) return .ignored;
    if (!ctrl &&
        !alt &&
        !meta &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown)) {
      _move(key == LogicalKeyboardKey.arrowUp ? -1 : 1);
      return .handled;
    }
    if (event is KeyDownEvent &&
        s.matches(
          .cycleFilter,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      final filters = _ClipboardFilter.values;
      _setFilter(filters[(_filter.index + 1) % filters.length]);
      return .handled;
    }
    if (event is KeyDownEvent &&
        s.matches(
          .previousFilter,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      final filters = _ClipboardFilter.values;
      _setFilter(filters[(_filter.index - 1) % filters.length]);
      return .handled;
    }

    final entry = _selected;
    if (entry == null || _error != null || _busy) return .ignored;
    if (entry.kind == .hidden &&
        s.matches(
          .clipboardRevealHidden,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      if (event is KeyDownEvent) unawaited(_reveal(entry));
      return .handled;
    }
    final action = _clipboardActions
        .forEntry(entry)
        .where(
          (action) => action.matches(
            key,
            ctrl: ctrl,
            shift: shift,
            alt: alt,
            meta: meta,
          ),
        )
        .firstOrNull;
    if (action == null) return .ignored;
    if (action.binding.isCopySelectionShortcut &&
        _searchFocus.hasFocus &&
        !_search.selection.isCollapsed) {
      return .ignored;
    }
    if (event is KeyDownEvent) unawaited(_perform(action.run));
    return .handled;
  }

  KeyEventResult _onAllKey(
    KeyEvent event, {
    required bool ctrl,
    required bool alt,
    required bool shift,
    required bool meta,
  }) {
    if (_all.showIndexes != alt) _rebuild(() => _all.showIndexes = alt);
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      if (!ctrl && !alt && !shift && !meta) {
        if (_allChoice == null && _all.rows.isNotEmpty) {
          // Leave the inline calculation for the first ranked row.
          if (key == LogicalKeyboardKey.arrowDown) _all.move(0);
        } else {
          _all.move(key == LogicalKeyboardKey.arrowUp ? -1 : 1);
        }
        return .handled;
      }
    }
    if (event is! KeyDownEvent) return .ignored;
    if (alt && !ctrl && !shift && !meta) {
      final index = _shortcutDigits.indexOf(key);
      if (_all.settled && index >= 0 && index < _all.rows.length) {
        _activateAll(_all.rows[index]);
        return .handled;
      }
    }
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (enter && !ctrl && !alt && !shift && !meta && !_all.settled) {
      _all.onSettled = () {
        if (_allChoice case final choice?) {
          _activateAll(choice);
        } else if (_calculator.hasInlineResult) {
          unawaited(_copyCalculatorResult());
        }
      };
      return .handled;
    }
    if (_allChoice?.web != null) {
      return _webShortcuts.handle(event, compact: true);
    }
    if (_allChoice?.file != null) {
      return _onFilesKey(event, ctrl: ctrl, alt: alt, shift: shift, meta: meta);
    }
    return .ignored;
  }
}
