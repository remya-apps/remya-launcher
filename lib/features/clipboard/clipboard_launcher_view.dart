part of 'clipboard_launcher.dart';

extension _LauncherView on _ClipboardLauncherState {
  bool get _allWithoutQuery => _scope == .all && _search.text.trim().isEmpty;

  Future<void> _openLauncherSettings() async {
    try {
      await Process.start(Platform.resolvedExecutable, const [
        '--settings',
      ], mode: .detached);
    } on ProcessException {
      if (mounted) {
        _rebuild(() => _status = l10n.couldNotOpenLauncherSettings);
      }
      return;
    }
    await _dismiss();
  }

  Widget _buildLauncher(BuildContext context) {
    final selected = _selected;
    final actions = selected == null || _error != null
        ? const <ClipboardAction>[]
        : _clipboardActions.forEntry(selected);
    return Focus(
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        if (!focused) _maskSecret();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final compact = constraints.maxWidth < 360;
          _tileColumns = constraints.maxWidth < 640 ? 3 : 6;
          final inset = compact ? 8.0 : 16.0;
          final top = compact || height < 420 ? inset : 70.0;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: .opaque,
                  onTap: _dismiss,
                  excludeFromSemantics: true,
                ),
              ),
              Align(
                alignment: .topCenter,
                child: Padding(
                  padding: .fromLTRB(inset, top, inset, inset),
                  child: GestureDetector(
                    behavior: .opaque,
                    onTap: () {
                      if (_calculator.actionsOpen) _closeCalculatorActions();
                      _apps.closeMenu();
                      _web.closeMenu();
                      _closeFilesMenu();
                    },
                    excludeFromSemantics: true,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        _calculator,
                        _apps,
                        _windows,
                        _web,
                        _files,
                        _all,
                      ]),
                      builder: (context, _) => LauncherPanel(
                        wide: _inClipboard || (_inFiles && _files.showPreview),
                        scope: _scope,
                        enabledScopes: _activeScopes.toSet(),
                        onScopeSelected: _setScope,
                        scrollBody:
                            !_inClipboard &&
                            !_inFiles &&
                            !_inApps &&
                            !_inWindows &&
                            !_inEmoji,
                        onOverlay: true,
                        compact: compact,
                        search: LauncherSearchField(
                          scope: _scope,
                          controller: _search,
                          focusNode: _searchFocus,
                          autofocus: true,
                          compact: compact,
                          queryToken: _inFiles
                              ? _filesQueryTokens(constraints.maxWidth * .36)
                              : _inWeb && _web.engine != null
                              ? LauncherQueryToken(
                                  _web.engine!.label,
                                  removeLabel: l10n.removeSearchEngine(
                                    engine: _web.engine!.label,
                                  ),
                                  onRemove: () => _setScope(
                                    .web,
                                    initialQuery: _search.text,
                                  ),
                                )
                              : null,
                          completionSuffix:
                              (_inFiles || _inWeb || _scope == .all) &&
                                  _searchFocus.hasFocus &&
                                  _search.selection.isCollapsed &&
                                  _search.selection.extentOffset ==
                                      _search.text.length &&
                                  _search.value.composing.isCollapsed
                              ? (_inFiles
                                    ? _files.completionSuffix
                                    : _web.completionSuffix(_search.text))
                              : null,
                          placeholder: _inFiles
                              ? (_files.contents
                                    ? l10n.searchInsideFiles
                                    : l10n.searchFilesByNameOrStartWith)
                              : _inWeb
                              ? l10n.searchHistoryBookmarksOrTypeAUrl
                              : _inClipboard
                              ? l10n.filterClipboard
                              : _inCalculator
                              ? _calculator.type.placeholder
                              : _inApps
                              ? (_apps.ready
                                    ? l10n.filterApps(count: _apps.result.total)
                                    : l10n.filterAppsByNameKindOrKeyword)
                              : _inWindows
                              ? l10n.filterWindowsByTitleOrClass
                              : _inEmoji
                              ? (_inSymbols
                                    ? l10n.searchSymbolsByNameOrCodePoint
                                    : l10n.searchEmojiPlaceholder)
                              : _inActions
                              ? l10n.filterActions
                              : l10n.searchLauncher,
                          onChanged: _searchChanged,
                          trailing: _inFiles && !compact
                              ? _filesSearchHint()
                              : _inWeb
                              ? _webSearchHint(context)
                              : _inApps && _apps.ready
                              ? AppsSearchHint(_apps)
                              : _inWindows && _windows.ready
                              ? Text(
                                  l10n.windowCount(
                                    count: _windows.windows.length,
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                )
                              : _inClipboard && _error == null
                              ? Text(
                                  l10n.itemCount(count: _visibleEntries.length),
                                  style: Theme.of(context).textTheme.bodySmall,
                                )
                              : _inCalculator &&
                                    _calculator.type != .auto &&
                                    _search.text.isEmpty
                              ? RemyaKeyHint(const [
                                  '⌫',
                                ], label: l10n.backToAutoLower)
                              : _inCalculator && _calculator.searchHint != null
                              ? Text(
                                  _calculator.searchHint!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                )
                              : null,
                        ),
                        body: _inClipboard
                            ? _clipboardBody(
                                selected,
                                actions,
                                compact: compact,
                              )
                            : _inFiles
                            ? _filesBody(compact: compact)
                            : _inCalculator
                            ? _calculatorBody(compact: compact)
                            : _inApps
                            ? AppsResults(
                                _apps,
                                tileColumns: _tileColumns,
                                onActions: _openAppActions,
                              )
                            : _inWindows
                            ? WindowsResults(_windows)
                            : _inWeb
                            ? _webBody()
                            : _inEmoji
                            ? _emojiBody()
                            : _shellBody(),
                        preview:
                            _inFiles &&
                                _files.showPreview &&
                                _files.groups.any(
                                  (group) => group.choices.isNotEmpty,
                                )
                            ? _filesPreview()
                            : null,
                        actions: _filesMenuEntry != null
                            ? _filesMenu(_filesMenuEntry!)
                            : _web.menuChoice != null
                            ? WebActionsMenu(
                                _web,
                                onKey: _webShortcuts.handleMenu,
                                onAction: _webShortcuts.runMenu,
                                shortcuts: _shortcuts,
                              )
                            : _calculator.actionsOpen
                            ? _calculatorActionsOverlay()
                            : _apps.menuApp != null
                            ? AppsActionsMenu(_apps)
                            : null,
                        footer: _footer(
                          actions,
                          selected,
                          singleLine:
                              constraints.maxWidth < 540 || height < 520,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openAppActions(AppChoice choice) {
    _closeFilesMenu(restoreFocus: false);
    _web.closeMenu(refocus: false);
    _filesSelectedInAll = false;
    _apps.select(choice);
    _apps.openMenu(choice.app!);
  }

  void _openAllActions(AllChoice choice) {
    _all.select(choice);
    if (choice.app case final app?) _openAppActions(app);
    if (choice.web case final page?) _openWebActions(page);
    if (choice.file?.entry case final entry?) unawaited(_openFilesMenu(entry));
  }

  Widget _shellBody() {
    if (_inActions) {
      if (_error != null) return _unavailable();
      if (_loading) return const RemyaLoadingBar();
      if (!_showsClear) return _Message(l10n.noMatchingActions);
      return LauncherResultRow(
        title: TextSpan(text: l10n.clearClipboardHistory2),
        subtitle: l10n.remyaLauncher,
        leading: const LauncherSymbolTile(.trash, selected: true),
        trailing: const RemyaKeyHint(['↵']),
        selected: true,
        onPressed: _busy ? null : _clear,
      );
    }
    final clipboardKeys = _shortcuts.scopeKeycaps(.clipboard);
    final clipboardRow = LauncherResultRow(
      title: TextSpan(text: l10n.clipboardHistory),
      subtitle: l10n.searchAndPasteRecentlyCopiedItems,
      leading: const LauncherSymbolTile(.clipboard),
      trailing: clipboardKeys.isEmpty ? null : RemyaKeyHint(clipboardKeys),
      onPressed: () => _setScope(.clipboard),
    );
    if (_allWithoutQuery) {
      return Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          AppsResults(
            _apps,
            tileColumns: _tileColumns,
            selectionVisible: !_filesActiveInAll,
            onActions: _openAppActions,
          ),
          if (_files.groups.isNotEmpty) _filesBody(compact: false, all: true),
          for (final scope in _activeScopes.skip(1))
            if (scope == .clipboard)
              clipboardRow
            else
              LauncherResultRow(
                title: TextSpan(
                  text: scope == .calculator ? l10n.calculator : scope.label,
                ),
                subtitle: switch (scope) {
                  .apps => l10n.searchInstalledApplications,
                  .files => l10n.searchFilesAndFolders,
                  .web => l10n.searchBrowsingHistoryBookmarksOrTheWeb,
                  .calculator => l10n.mathUnitsCurrencyDatesTimeZonesNumber,
                  .windows => l10n.focusAnOpenWindowOrMoveIt,
                  .emoji => l10n.findAndCopyEmojiAndSymbols,
                  _ => '',
                },
                leading: LauncherSymbolTile(scope.icon),
                trailing: switch (_shortcuts.scopeKeycaps(scope)) {
                  final keys when keys.isNotEmpty => RemyaKeyHint(keys),
                  _ => null,
                },
                onPressed: () => _setScope(scope),
              ),
        ],
      );
    }
    final list = AllResultsView(
      _all,
      selectionVisible: _allChoice != null,
      onActivate: _activateAll,
      onActions: _openAllActions,
      onDrag: (entry) => unawaited(_beginFileDrag(entry)),
    );
    final calculator = _calculator.hasInlineResult
        ? CalculatorInlineResult(
            controller: _calculator,
            onOpenInCalc: () =>
                _setScope(.calculator, initialQuery: _search.text),
            onCopy: () => unawaited(_copyCalculatorResult()),
          )
        : null;
    if (calculator == null &&
        _all.settled &&
        _all.rows.isEmpty &&
        _web.result?.enabledProfileCount == 0) {
      return _webBody();
    }
    // An app match keeps Enter, so it stays above the calculation.
    final first = _all.rows.firstOrNull;
    final rowsFirst = first != null && (first.app != null || first.isDirect);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: calculator == null ? 0 : 8,
      children: [
        if (!rowsFirst) ?calculator,
        list,
        if (rowsFirst) ?calculator,
        if (_all.settled && _all.rows.isEmpty && calculator == null)
          _Message(l10n.noMatchingResults),
      ],
    );
  }

  Widget _clipboardBody(
    ClipboardEntry? selected,
    List<ClipboardAction> actions, {
    required bool compact,
  }) {
    if (_error != null) return _unavailable();
    if (_loading && _entries.isEmpty) {
      return LinearProgressIndicator(
        semanticsLabel: l10n.loadingClipboardHistory,
      );
    }
    final visible = _visibleEntries;
    final counts = <String, int>{
      for (final filter in _ClipboardFilter.values)
        filter.label: _entries
            .where(
              (entry) => _matchesQuery(entry) && filter.accepts(entry.kind),
            )
            .length,
    };
    final filterKeys = _shortcuts.keycapsOf(.cycleFilter);
    final filters = LauncherFilters(
      shortcut: filterKeys.isEmpty ? null : RemyaKeyHint(filterKeys),
      counts: counts,
      selected: _filter.label,
      onSelected: (label) => _setFilter(
        _ClipboardFilter.values.firstWhere((filter) => filter.label == label),
      ),
    );
    if (visible.isEmpty) {
      return Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          filters,
          _Message(
            _entries.isEmpty
                ? _enabled
                      ? l10n.clipboardHistoryIsEmpty
                      : l10n.clipboardHistoryIsPaused
                : l10n.noMatchingClipboardEntries,
          ),
        ],
      );
    }

    return ClipboardHistory(
      entries: visible,
      selectedId: _selectedId,
      client: widget.client,
      scroll: _historyScroll,
      filters: filters,
      paused: !_enabled,
      compact: compact,
      preview: selected == null
          ? const SizedBox.shrink()
          : _preview(selected, actions, compact: compact),
      onSelected: (entry) {
        _rebuild(() => _select(entry));
        _searchFocus.requestFocus();
      },
      pinKeycaps: _shortcuts.keycapsOf(.clipboardPin),
      onPaste: _busy
          ? null
          : (entry) => _perform(() => _clipboardActions.paste(entry)),
    );
  }

  Widget _preview(
    ClipboardEntry selected,
    List<ClipboardAction> actions, {
    required bool compact,
  }) {
    final hints = [
      for (final action in actions)
        if (action.inPreview) action.hint,
      if (selected.kind == .color && clipboardColor(selected.color) != null)
        RemyaKeyHint(const ['Alt', '1–4'], label: l10n.pasteInThatFormat),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: .circular(20),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: SingleChildScrollView(
        key: ValueKey(selected.id),
        child: FutureBuilder<ClipboardDetail>(
          future: _detail,
          builder: (context, snapshot) {
            final detail = snapshot.connectionState == .done
                ? snapshot.data
                : null;
            if (selected.kind == .command) _shownCommandPreview = detail?.text;
            if (snapshot.hasError) {
              return _Message(l10n.previewUnavailable);
            }
            return ClipboardLivePreview(
              entry: selected,
              compact: compact,
              detail: detail,
              hints: hints,
              revealed: _revealed,
              onColor: _busy
                  ? null
                  : (value) =>
                        _perform(() => _clipboardActions.pasteText(value)),
            );
          },
        ),
      ),
    );
  }

  Widget _unavailable() => Wrap(
    crossAxisAlignment: .center,
    children: [
      _Message(_error!),
      TextButton(
        onPressed: _loading ? null : _startWatch,
        child: Text(l10n.retry),
      ),
    ],
  );

  LauncherFooter _footer(
    List<ClipboardAction> actions,
    ClipboardEntry? selected, {
    required bool singleLine,
  }) {
    final footer = _scopeFooter(actions, selected, singleLine: singleLine);
    if (!_allWithoutQuery) return footer;
    final settingsKeys = _shortcuts.keycapsOf(.openSettings);
    return LauncherFooter(
      singleLine: singleLine,
      leading: footer.leading,
      trailing: [
        ...footer.trailing,
        if (settingsKeys.isNotEmpty)
          RemyaKeyHint(settingsKeys, label: l10n.launcherSettings),
      ],
    );
  }

  LauncherFooter _scopeFooter(
    List<ClipboardAction> actions,
    ClipboardEntry? selected, {
    required bool singleLine,
  }) {
    if ((_status ??
            ((_inFiles || _filesActiveInAll) ? _files.status : null) ??
            ((_inWeb || _webActiveInAll) ? _web.status : null))
        case final status?) {
      return LauncherFooter(leading: [RemyaKeyHint(const [], label: status)]);
    }
    if (_inFiles || _filesActiveInAll || _filesMenuEntry != null) {
      return _filesFooter(singleLine);
    }
    if (_inWeb || _webActiveInAll) {
      return webFooter(_web, singleLine: singleLine, shortcuts: _shortcuts);
    }
    if (_inWindows) return windowsFooter(_windows, singleLine: singleLine);
    if (_inApps ||
        (_scope == .all &&
            (_all.active ? _allChoice?.app : _apps.selected) != null)) {
      return appsFooter(_apps, singleLine: singleLine);
    }
    if (_inCalculator) return _calculatorFooter(singleLine: singleLine);
    if (_inEmoji) return _emojiFooter(singleLine: singleLine);
    final revealKeys = _shortcuts.keycapsOf(.clipboardRevealHidden);
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        if (_inClipboard)
          for (final action in actions)
            if (action.inFooter) action.hint,
        if (_scope == .all && _calculator.hasInlineResult) ...[
          RemyaKeyHint(const ['↵'], label: l10n.copy),
          RemyaKeyHint(const ['Tab'], label: _calculator.openLabel),
        ],
        if (!_inClipboard) RemyaKeyHint(const ['Esc'], label: l10n.close),
      ],
      trailing: [
        if (selected?.kind == .hidden &&
            _error == null &&
            revealKeys.isNotEmpty)
          RemyaKeyHint(revealKeys, label: l10n.revealHidden),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(horizontal: 12, vertical: 12),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}
