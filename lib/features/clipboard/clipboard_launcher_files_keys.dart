part of 'clipboard_launcher.dart';

const _shortcutDigits = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

extension _FilesKeyboard on _ClipboardLauncherState {
  KeyEventResult _onFilesKey(
    KeyEvent event, {
    required bool ctrl,
    required bool alt,
    required bool shift,
    required bool meta,
  }) {
    if (_filesShowIndexes != alt) _rebuild(() => _filesShowIndexes = alt);
    if (event is KeyUpEvent || _emojiComposing) return .ignored;
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    final s = _shortcuts;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    final up = key == LogicalKeyboardKey.arrowUp;
    final arrow = up || key == LogicalKeyboardKey.arrowDown;
    final choice = _files.selected;
    if (_filesMenuEntry case final menu?) {
      final items = _fileMenuItems(menu);
      if (down &&
          (key == LogicalKeyboardKey.escape ||
              s.matches(
                .openActions,
                key,
                ctrl: ctrl,
                shift: shift,
                alt: alt,
                meta: meta,
              ))) {
        if (_filesChoosingApp && key == LogicalKeyboardKey.escape) {
          _rebuild(() {
            _filesChoosingApp = false;
            _filesMenuIndex = 0;
            _filesMenuQuery.clear();
          });
        } else {
          _closeFilesMenu();
        }
        return .handled;
      }
      if (arrow && !alt) {
        if (items.isNotEmpty) {
          _rebuild(
            () => _filesMenuIndex = (_filesMenuIndex + (up ? -1 : 1)).clamp(
              0,
              items.length - 1,
            ),
          );
        }
        return .handled;
      }
      if (alt && !ctrl && !shift && !meta && down && _filesChoosingApp) {
        final index = _shortcutDigits.indexOf(key);
        if (index >= 0 && index < items.length) {
          items[index].run();
          return .handled;
        }
      }
      if (enter && !alt && !ctrl && !shift && !meta) {
        if (down && items.isNotEmpty) {
          items[_filesMenuIndex.clamp(0, items.length - 1)].run();
        }
        return .handled;
      }
      return .ignored;
    }

    if (arrow && !alt && !shift && !meta) {
      _files.move(up ? -1 : 1, byGroup: ctrl);
      return .handled;
    }
    if (alt && !ctrl && !shift && !meta && down) {
      final index = _shortcutDigits.indexOf(key);
      final choices = _files.mode == .empty && _inFiles
          ? _files.groups.where((group) => group.tiles).firstOrNull?.choices ??
                _files.choices
          : _files.choices;
      if (index >= 0 && index < choices.length) {
        _files.select(choices[index]);
        _activateFileChoice(choices[index]);
        return .handled;
      }
    }
    if (((ctrl &&
                !shift &&
                !alt &&
                !meta &&
                key == LogicalKeyboardKey.backspace) ||
            s.matches(
              .filesParentDirectory,
              key,
              ctrl: ctrl,
              shift: shift,
              alt: alt,
              meta: meta,
            )) &&
        _inFiles &&
        _files.mode == .path &&
        _search.selection.isCollapsed) {
      _goFileParent();
      return .handled;
    }
    if (down &&
        _inFiles &&
        s.matches(
          .searchFileContents,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      _switchFilesContents();
      return .handled;
    }
    if (down &&
        _inFiles &&
        s.matches(
          .filesToggleHidden,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(_files.toggleHidden());
      return .handled;
    }
    if (down &&
        _inFiles &&
        s.matches(
          .filesTogglePreview,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(_files.togglePreview());
      return .handled;
    }
    if (_files.undoId != null &&
        s.matches(
          .filesUndo,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      if (down) {
        unawaited(
          _performFileAction('undo', params: {'undoId': _files.undoId}),
        );
      }
      return .handled;
    }
    if (ctrl &&
        !shift &&
        !alt &&
        !meta &&
        key == LogicalKeyboardKey.arrowRight &&
        _files.contents &&
        choice?.entry != null) {
      if (down) _files.expand(choice!);
      return .handled;
    }

    if (!ctrl &&
        !shift &&
        !alt &&
        !meta &&
        down &&
        key == LogicalKeyboardKey.backspace &&
        _search.text.isEmpty &&
        _inFiles) {
      if (_files.filters.isNotEmpty) {
        _files.filters.removeLast();
        _changeFilesQuery('');
        return .handled;
      }
      if (_files.contents) {
        _switchFilesContents();
        return .handled;
      }
      if (_files.mode == .path) {
        _files.clearBrowseDirectory();
        _changeFilesQuery('');
        return .handled;
      }
    }

    if (!ctrl && !shift && !alt && !meta && down && _inFiles) {
      if (key == LogicalKeyboardKey.arrowRight &&
          _search.selection.isCollapsed &&
          _cursorUtf16() == _search.text.length) {
        if (_files.acceptFilterCandidate() case final query?) {
          _changeFilesQuery(query);
          return .handled;
        }
        if (_files.completion case final path? when path != _search.text) {
          _changeFilesQuery(path);
          return .handled;
        }
      }
      if ((key, choice?.entry) case (LogicalKeyboardKey.tab, final entry?)
          when entry.isDirectory && _files.completionSuffix == null) {
        _files.browseOpaqueDirectory(entry);
        _changeFilesQuery('');
        return .handled;
      }
    }

    final entry = choice?.entry;
    if (s.matches(
      .filesOpenTerminal,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (down) {
        if (choice?.isCreate == true) {
          unawaited(_createFile(directory: true));
        } else if (entry != null) {
          unawaited(_performFileAction('terminal', entry: entry));
        }
      }
      return .handled;
    }
    if (s.matches(
      .filesRunInTerminal,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (down && entry != null) {
        unawaited(_performFileAction('run', entry: entry));
      }
      return .handled;
    }
    if (enter && !ctrl && !shift && !alt && !meta) {
      if (down && choice != null) _activateFileChoice(choice);
      return .handled;
    }
    if (entry == null || !down) return .ignored;
    if (s.matches(
      .openActions,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      unawaited(_openFilesMenu(entry));
      return .handled;
    }
    if (s.matches(
      .filesOpenWith,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      unawaited(_openFilesMenu(entry, chooseApp: true));
      return .handled;
    }
    String? action;
    if (!entry.isDirectory &&
        s.matches(
          .filesOpenInEditor,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'editor';
    } else if (s.matches(
      .filesReveal,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'reveal';
    } else if (s.matches(
      .filesCopyPath,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (s.bindingOf(.filesCopyPath)?.isCopySelectionShortcut == true &&
          _searchFocus.hasFocus &&
          !_search.selection.isCollapsed) {
        return .ignored;
      }
      action = 'copyPath';
    } else if (s.matches(
      .filesCopyFile,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = 'copyFile';
    } else if (!entry.isPlace &&
        s.matches(
          .filesRename,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'rename';
    } else if (s.matches(
      .filesPin,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      action = entry.pinned ? 'unpin' : 'pin';
    } else if (entry.group == 'recent' &&
        s.matches(
          .filesForgetRecent,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'forget';
    } else if (!entry.isPlace &&
        s.matches(
          .filesMoveToTrash,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      action = 'trash';
    }
    if (action == null) return .ignored;
    unawaited(_performFileAction(action, entry: entry));
    return .handled;
  }

  void _goFileParent() {
    final text = _search.text;
    if (text.isEmpty) {
      _files.clearBrowseDirectory();
      _changeFilesQuery('');
      return;
    }
    final trimmed = text.endsWith('/')
        ? text.substring(0, text.length - 1)
        : text;
    final separator = trimmed.lastIndexOf('/');
    if (separator < 0) {
      if (text == '/') return;
      final directory = _files.result?.directory;
      _changeFilesQuery(
        directory == null || directory == text ? '' : '$directory/',
      );
      return;
    }
    _changeFilesQuery(text.substring(0, separator + 1));
  }

  KeyEventResult _onAllFilesKey(
    KeyEvent event, {
    required bool ctrl,
    required bool alt,
    required bool shift,
    required bool meta,
  }) {
    if (_files.choices.isEmpty || _apps.menuApp != null) return .ignored;
    if (!ctrl && !alt && !shift && !meta && event is! KeyUpEvent) {
      final key = event.logicalKey;
      final lastApp = _apps.choices.lastOrNull;
      if (_filesActiveInAll &&
          lastApp != null &&
          key == LogicalKeyboardKey.arrowUp &&
          _files.selected?.key == _files.choices.first.key) {
        _apps.select(lastApp);
        _rebuild(() => _filesSelectedInAll = false);
        return .handled;
      }
      if (!_filesActiveInAll &&
          lastApp != null &&
          key == LogicalKeyboardKey.arrowDown &&
          _apps.selected?.id == lastApp.id) {
        _files.select(_files.choices.first);
        _rebuild(() => _filesSelectedInAll = true);
        return .handled;
      }
    }
    if (!_filesActiveInAll) return .ignored;
    return _onFilesKey(event, ctrl: ctrl, alt: alt, shift: shift, meta: meta);
  }
}
