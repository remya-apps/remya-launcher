part of 'clipboard_launcher.dart';

extension _CalculatorLauncher on _ClipboardLauncherState {
  KeyEventResult _onCalculatorKey(
    LogicalKeyboardKey key, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    required bool meta,
  }) {
    final s = _shortcuts;
    if (s.matches(
      .openActions,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (_calculator.actionsOpen) {
        _closeCalculatorActions();
      } else {
        _openCalculatorActions();
      }
      return .handled;
    }
    if (s.matches(
      .cycleFilter,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      _calculator.cycleType(1);
      return .handled;
    }
    if (s.matches(
      .previousFilter,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      _calculator.cycleType(-1);
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowRight &&
        !ctrl &&
        !shift &&
        !alt &&
        !meta &&
        _search.selection.isCollapsed &&
        _search.selection.extentOffset == _search.text.length &&
        _search.value.composing.isCollapsed) {
      if (_calculator.pendingCorrectionEdit ?? _calculator.pendingCompletionEdit
          case final edit?) {
        _applyCalculatorEdit(edit);
        return .handled;
      }
      if (_search.text.trim().isEmpty && _calculator.selectedHistory != null) {
        _fillCalculatorQuery(_calculator.selectedHistory!.query);
        return .handled;
      }
      if (_search.text.trim().isEmpty && _calculator.selectedExample != null) {
        _fillCalculatorQuery(_calculator.selectedExample!.query);
        return .handled;
      }
      if (_calculator.selectedCatalogEntry case final entry?) {
        _fillCalculatorQuery(entry.insertText);
        return .handled;
      }
    }
    if (s.matches(
      .calculatorCycleBitWidth,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      _calculator.cycleBitWidth();
      return .handled;
    }
    if ((_calculator.selectedCandidate?.kind == 'currency' ||
            _calculator.hasRateDiagnostic) &&
        s.matches(
          .calculatorRefreshRates,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(_calculator.refreshRates());
      return .handled;
    }
    if (_calculator.candidates.length > 1 &&
        s.matches(
          .calculatorCycleReading,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      _calculator.cycleCandidate(1);
      return .handled;
    }
    if (s.matches(
          .calculatorCopyExpression,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        ) ||
        (ctrl && shift && !alt && !meta && key == LogicalKeyboardKey.keyC)) {
      final expr = _calculator.selectedCandidate?.normalized ?? _search.text;
      if (expr.isNotEmpty) unawaited(_copyPlainText(expr));
      return .handled;
    }
    if (_calculator.isCopyableResult &&
        s.matches(
          .calculatorPasteResult,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(_pasteCalculatorResult());
      return .handled;
    }
    if (_calculator.canSaveVariable &&
        s.matches(
          .calculatorSaveVariable,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(_promptSaveVariable(_search.text));
      return .handled;
    }
    if (alt && !ctrl && !shift && !meta) {
      const formatKeys = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
      ];
      final index = formatKeys.indexOf(key);
      final candidate = _calculator.selectedCandidate;
      if (index >= 0 &&
          _calculator.completions.isNotEmpty &&
          index < _calculator.completions.length) {
        if (_calculator.completions[index].edit case final edit?) {
          _applyCalculatorEdit(edit);
          return .handled;
        }
      }
      if (index >= 0 &&
          _calculator.candidates.length > 1 &&
          index < _calculator.candidates.length) {
        _calculator.selectCandidate(_calculator.candidates[index].id);
        return .handled;
      }
      final formats = candidate?.numberedFormats ?? const [];
      final format = index >= 0 && index < formats.length
          ? formats[index]
          : null;
      if (format != null) {
        _calculator.selectFormat(format.id);
        unawaited(
          _copyCalculatorResult(
            formatIdOverride: format.id,
            copyFloatBits: true,
          ),
        );
        return .handled;
      }
    }
    if (key == LogicalKeyboardKey.tab && !ctrl && !alt && !meta) {
      return _handleCalculatorTab(reverse: shift);
    }
    if ((key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown) &&
        !ctrl &&
        !alt &&
        !meta) {
      final delta = key == LogicalKeyboardKey.arrowUp ? -1 : 1;
      if (_calculator.shouldShowError && _calculator.suggestions.isNotEmpty) {
        _calculator.moveSuggestion(delta);
        return .handled;
      }
      if (_search.text.trim().isEmpty &&
          (_calculator.historyEntries.isNotEmpty ||
              _calculator.examples.isNotEmpty)) {
        _calculator.moveEntrySelection(delta);
        return .handled;
      }
      if (_calculator.completions.length > 1) {
        _calculator.moveCompletionSelection(delta);
        return .handled;
      }
      if (_calculator.catalogEntries.length > 1 &&
          _calculator.selectedCandidate == null) {
        _calculator.moveCatalogSelection(delta);
        return .handled;
      }
      if (_calculator.candidates.length > 1) {
        _calculator.cycleCandidate(delta);
        return .handled;
      }
      return .ignored;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !ctrl &&
        !alt &&
        !shift &&
        !meta) {
      if (_calculator.hasPendingError) {
        _calculator.revealErrorNow();
        return .handled;
      }
      if (_calculator.shouldShowError && _calculator.suggestions.isNotEmpty) {
        final suggestion =
            _calculator.suggestions[_calculator.selectedSuggestionIndex];
        if (suggestion.replacement case final edit?) {
          _applyCalculatorEdit(edit);
        } else {
          _fillCalculatorQuery(suggestion.label);
        }
        return .handled;
      }
      if (_calculator.selectedCompletion?.edit case final edit?) {
        _applyCalculatorEdit(edit);
        return .handled;
      }
      if (_search.text.trim().isEmpty && _calculator.selectedHistory != null) {
        unawaited(_copyCalculatorAnswer(_calculator.selectedHistory!.copyText));
        return .handled;
      }
      if (_search.text.trim().isEmpty && _calculator.selectedExample != null) {
        _fillCalculatorQuery(_calculator.selectedExample!.query);
        return .handled;
      }
      if (_calculator.isCopyableResult) {
        unawaited(_copyCalculatorResult());
        return .handled;
      }
      if (_calculator.selectedCatalogEntry case final entry?) {
        if (entry.definition case final definition?) {
          unawaited(_copyCalculatorAnswer(definition));
        } else {
          _fillCalculatorQuery(entry.insertText);
        }
        return .handled;
      }
      return .ignored;
    }
    if (_search.text.trim().isEmpty &&
        _calculator.selectedHistory != null &&
        s.matches(
          .calculatorDeleteHistory,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      unawaited(
        _calculator.deleteHistory(_calculator.selectedHistory!.historyId),
      );
      return .handled;
    }
    if (_search.text.trim().isEmpty &&
        _calculator.selectedHistory != null &&
        s.matches(
          .calculatorPinHistory,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      final entry = _calculator.selectedHistory!;
      unawaited(
        _calculator.setHistoryPinned(entry.historyId, pinned: !entry.isPinned),
      );
      return .handled;
    }
    return .ignored;
  }

  KeyEventResult _handleCalculatorTab({required bool reverse}) {
    if ((_calculator.selectedCandidate?.formats.length ?? 0) > 1) {
      _calculator.cycleFormat(reverse ? -1 : 1);
      return .handled;
    }
    if (_calculator.candidates.length > 1) {
      _calculator.cycleCandidate(reverse ? -1 : 1);
      return .handled;
    }
    return .ignored;
  }

  void _applyCalculatorEdit(CalculatorTextEdit edit) {
    final next = edit.applyTo(_search.value);
    if (next == null) return;
    _search.value = next;
    _searchFocus.requestFocus();
    _calculator.updateQuery(
      next.text,
      cursorUtf16: next.selection.extentOffset,
    );
  }

  /// Puts [query] in the field. A leading `date:` pins that type instead.
  void _fillCalculatorQuery(String query) {
    final (type, text) = CalculatorType.split(query) ?? (null, query);
    _search.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _searchFocus.requestFocus();
    _calculator.updateQuery(text, cursorUtf16: text.length, type: type);
  }

  Future<void> _pasteCalculatorResult() async {
    final result = await _calculator.commitSelected();
    if (result == null || result.isEmpty || !mounted) return;
    await _perform(() => _clipboardActions.pasteText(result));
  }

  Future<void> _copyCalculatorResult({
    String? formatIdOverride,
    bool copyFloatBits = false,
  }) async {
    final text = await _calculator.commitSelected(
      formatIdOverride: formatIdOverride,
      copyFloatBits: copyFloatBits,
    );
    if (text == null || text.isEmpty) return;
    await _copyCalculatorAnswer(text);
  }

  Future<void> _copyCalculatorAnswer(String text) => _copyPlainText(text);

  void _openCalculatorActions() {
    if (!_calculator.canOpenActions) return;
    _calculator.openActions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _calculator.actionsOpen) _actionsFocus.requestFocus();
    });
  }

  void _closeCalculatorActions() {
    _calculator.closeActions();
    _searchFocus.requestFocus();
  }

  List<CalculatorMenuAction> _currentCalculatorActions() =>
      _calculator.buildActions(
        onCopyAnswer: _copyCalculatorAnswer,
        onCopyExpression: _copyPlainText,
        onCommitAndCopy: _copyCalculatorResult,
        onEditQuery: _fillCalculatorQuery,
        onSaveVariable: _promptSaveVariable,
        onPasteResult: _pasteCalculatorResult,
        onClearHistory: _confirmClearCalculatorHistory,
        shortcuts: _shortcuts,
      );

  Future<void> _promptSaveVariable(String expression) async {
    if (!mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _SaveVariableDialog(expression),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final error = await _calculator.saveVariable(name, expression);
    if (!mounted) return;
    _rebuild(() {
      _status = error ?? l10n.savedVariable(name: name);
    });
    _searchFocus.requestFocus();
  }

  Future<void> _confirmClearCalculatorHistory() async {
    if (!mounted) return;
    final hasPinned = _calculator.hasPinnedHistory;
    var includePinned = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(l10n.clearCalculatorHistory2),
          content: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Text(
                hasPinned
                    ? l10n.unpinnedCalculationsOfEveryTypeWillBe
                    : l10n.allCalculatorHistoryWillBeRemoved,
              ),
              if (hasPinned)
                CheckboxListTile(
                  value: includePinned,
                  contentPadding: .zero,
                  controlAffinity: .leading,
                  title: Text(l10n.includePinnedItems),
                  onChanged: (value) =>
                      setDialogState(() => includePinned = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.clearHistory),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _calculator.clearHistory(includePinned: includePinned);
    if (!mounted) return;
    _rebuild(() => _status = l10n.calculatorHistoryCleared);
    _searchFocus.requestFocus();
  }

  Future<void> _runCalculatorAction(CalculatorMenuAction action) async {
    _closeCalculatorActions();
    await action.run();
  }

  KeyEventResult _onActionsKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    if (event is! KeyDownEvent) return .ignored;
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrl = keys.isControlPressed;
    final shift = keys.isShiftPressed;
    final alt = keys.isAltPressed;
    final meta =
        keys.isMetaPressed ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.superKey);

    if (key == LogicalKeyboardKey.escape ||
        _shortcuts.matches(
          .openActions,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      _closeCalculatorActions();
      return .handled;
    }
    final actions = _currentCalculatorActions();
    if (key == LogicalKeyboardKey.arrowUp ||
        (key == LogicalKeyboardKey.tab && shift)) {
      _calculator.moveActionSelection(-1, actions.length);
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowDown ||
        (key == LogicalKeyboardKey.tab && !shift)) {
      _calculator.moveActionSelection(1, actions.length);
      return .handled;
    }
    if (key == LogicalKeyboardKey.enter && actions.isNotEmpty) {
      final index = _calculator.actionIndex.clamp(0, actions.length - 1);
      unawaited(_runCalculatorAction(actions[index]));
      return .handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      final current = _calculator.actionFilter;
      if (current.isNotEmpty) {
        _calculator.updateActionFilter(
          current.substring(0, current.length - 1),
        );
      }
      return .handled;
    }
    final char = event.character;
    if (char != null &&
        char.isNotEmpty &&
        !ctrl &&
        !alt &&
        char.codeUnitAt(0) >= 32) {
      _calculator.updateActionFilter('${_calculator.actionFilter}$char');
      return .handled;
    }
    return .handled;
  }

  Widget _calculatorBody({required bool compact}) => CalculatorResults(
    controller: _calculator,
    compact: compact,
    onCopyResult: () => unawaited(_copyCalculatorResult()),
    onCopyText: (text) => unawaited(_copyCalculatorAnswer(text)),
    onApplyEdit: _applyCalculatorEdit,
    onFillQuery: _fillCalculatorQuery,
    onActions: _openCalculatorActions,
    onClearHistory: () => unawaited(_confirmClearCalculatorHistory()),
    shortcuts: _shortcuts,
  );

  Widget _calculatorActionsOverlay() {
    final actions = _currentCalculatorActions();
    return Focus(
      focusNode: _actionsFocus,
      onKeyEvent: _onActionsKey,
      child: LauncherActionsMenu(
        title: _calculator.actionFilter.isEmpty
            ? switch (_calculator.selectedCandidate) {
                final candidate? => splitApproximate(
                  candidate.primaryDisplay(_calculator.selectedFormatId),
                ).$1,
                null => l10n.calculatorActions,
              }
            : l10n.filterNamed(filter: _calculator.actionFilter),
        actions: [
          for (final action in actions)
            LauncherAction(
              action.label,
              action.icon,
              action.keys,
              destructive: action.destructive,
              onPressed: () => unawaited(_runCalculatorAction(action)),
            ),
        ],
        selectedIndex: actions.isEmpty
            ? 0
            : _calculator.actionIndex.clamp(0, actions.length - 1),
      ),
    );
  }

  LauncherFooter _calculatorFooter({required bool singleLine}) {
    if (_calculator.actionsOpen) {
      return LauncherFooter(
        singleLine: singleLine,
        leading: [
          RemyaKeyHint(const ['↵'], label: l10n.runAction),
          RemyaKeyHint(const ['Esc'], label: l10n.back),
        ],
        trailing: [
          RemyaKeyHint(const ['↑', '↓'], label: l10n.navigate),
        ],
      );
    }
    final s = _shortcuts;
    final actionsKeys = s.keycapsOf(.openActions);
    if (_search.text.trim().isEmpty) {
      final selectedHistory = _calculator.selectedHistory;
      final pinKeys = s.keycapsOf(.calculatorPinHistory);
      final deleteKeys = s.keycapsOf(.calculatorDeleteHistory);
      return LauncherFooter(
        singleLine: singleLine,
        leading: [
          if (selectedHistory != null) ...[
            RemyaKeyHint(const ['↵'], label: l10n.copyResult),
            RemyaKeyHint(const ['→'], label: l10n.editQuery),
            if (pinKeys.isNotEmpty)
              RemyaKeyHint(
                pinKeys,
                label: selectedHistory.isPinned ? l10n.unpin : l10n.pin,
              ),
            if (deleteKeys.isNotEmpty)
              RemyaKeyHint(deleteKeys, label: l10n.delete),
          ] else ...[
            if (_calculator.selectedExample != null)
              RemyaKeyHint(const ['↵'], label: l10n.useExample),
            RemyaKeyHint(const [
              'Esc',
            ], label: _calculator.type == .auto ? l10n.close : l10n.backToAuto),
          ],
        ],
        trailing: [
          if (_calculator.canOpenActions && actionsKeys.isNotEmpty)
            RemyaKeyHint(actionsKeys, label: l10n.actions),
        ],
      );
    }
    if (_calculator.shouldShowError && _calculator.suggestions.isNotEmpty) {
      return LauncherFooter(
        singleLine: singleLine,
        leading: [
          RemyaKeyHint(const ['↵'], label: l10n.useSuggestion),
          RemyaKeyHint(const ['↑', '↓'], label: l10n.choose),
        ],
        trailing: [
          RemyaKeyHint(const ['Esc'], label: l10n.keepEditing),
        ],
      );
    }
    final formatCount = _calculator.selectedCandidate?.formats.length ?? 0;
    final filterKeys = s.keycapsOf(.cycleFilter);
    final bitWidthKeys = s.keycapsOf(.calculatorCycleBitWidth);
    final refreshRatesKeys = s.keycapsOf(.calculatorRefreshRates);
    final readingKeys = s.keycapsOf(.calculatorCycleReading);
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        if (_calculator.hasPendingCompletionOrCorrection)
          RemyaKeyHint(const ['→'], label: l10n.applyEdit),
        if (_calculator.isCopyableResult)
          RemyaKeyHint(const ['↵'], label: l10n.copy),
        if (formatCount > 1)
          RemyaKeyHint(const ['Tab'], label: l10n.nextFormat),
        if (_calculator.shouldShowError && _calculator.type != .auto) ...[
          if (filterKeys.isNotEmpty)
            RemyaKeyHint(filterKeys, label: l10n.changeType),
          RemyaKeyHint(const ['Esc'], label: l10n.keepEditing),
        ],
        if (_calculator.selectedCandidate?.kind == 'programmer') ...[
          RemyaKeyHint(const ['Alt', '1–4'], label: l10n.copyFormat),
          if (bitWidthKeys.isNotEmpty)
            RemyaKeyHint(bitWidthKeys, label: l10n.bitWidth),
        ],
        if (_calculator.selectedCandidate?.kind == 'float_format')
          RemyaKeyHint(const ['Alt', '1–3'], label: l10n.copyBits),
        if (_calculator.selectedCandidate?.kind == 'currency' &&
            refreshRatesKeys.isNotEmpty)
          RemyaKeyHint(refreshRatesKeys, label: l10n.refreshRates),
        if (_calculator.candidates.length > 1 && readingKeys.isNotEmpty)
          RemyaKeyHint(readingKeys, label: l10n.nextReading),
        if (_calculator.selectedCatalogEntry != null)
          RemyaKeyHint(const ['→'], label: l10n.insertSymbol),
      ],
      trailing: [
        if (_calculator.canOpenActions && actionsKeys.isNotEmpty)
          RemyaKeyHint(actionsKeys, label: l10n.actions),
      ],
    );
  }
}

class _SaveVariableDialog extends StatefulWidget {
  const _SaveVariableDialog(this.expression);

  final String expression;

  @override
  State<_SaveVariableDialog> createState() => _SaveVariableDialogState();
}

class _SaveVariableDialogState extends State<_SaveVariableDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) return;
    Navigator.pop(context, trimmed);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(l10n.saveVariable),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Text(
            l10n.expressionValue(expression: widget.expression),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextField(
            autofocus: true,
            controller: _name,
            decoration: InputDecoration(
              labelText: l10n.variableName,
              hintText: l10n.eGTaxRate,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(l10n.save)),
    ],
  );
}
