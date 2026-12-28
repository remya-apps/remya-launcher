part of 'clipboard_launcher.dart';

enum _CharFilter {
  all,
  emoji,
  symbols;

  String get label => switch (this) {
    .all => l10n.all,
    .emoji => l10n.emoji,
    .symbols => l10n.symbols,
  };
}

extension _LauncherEmoji on _ClipboardLauncherState {
  Future<void> _loadEmojiOptions(int session) async {
    try {
      final load = widget.loadEmojiPreferences;
      final preferences = load == null
          ? await EmojiPreferences.read()
          : await load();
      List<String> ids = const [];
      if (preferences.recents) {
        try {
          ids = await _emojiRecents.read();
        } on Object {
          // A local state error should not disable the paste preference.
        }
      }
      if (!mounted || session != _emojiSession) return;
      _rebuild(() => _emojiPreferences = preferences);
      if (ids.isNotEmpty) _showEmojiRecents(ids);
    } on Object {
      // Search stays usable with no Core connection or local state.
    }
  }

  void _showEmojiRecents(List<String> ids) {
    _rebuild(() {
      _recentEmojiIds = ids;
      final catalog = _emojiCatalog;
      if (_inSymbols ||
          _emojiComposing ||
          _search.text.trim().isNotEmpty ||
          _emojiLoading ||
          _emojiUnavailable ||
          catalog == null) {
        return;
      }
      final selected = _emojiSelection == 0 ? null : _selectedEmoji?.emoji;
      _emojiResults = [
        ...catalog.browse(locale: _emojiLocale, recentIds: ids),
        if (_inAllChars) ...?_symbolCatalog?.browse(locale: _emojiLocale),
      ];
      final index = _emojiResults.indexWhere((item) => item.emoji == selected);
      _emojiSelection = index < 0 ? 0 : index;
    });
  }

  bool get _canPasteEmoji =>
      _emojiPreferences.autoPaste && widget.platform.canPasteToPreviousWindow;

  void _setCharFilter(_CharFilter filter) {
    if (_charFilter == filter) return;
    _charFilter = filter;
    _queueEmojiSearch(_search.text);
    _searchFocus.requestFocus();
  }

  void _queueEmojiSearch(String query) {
    _emojiDelay?.cancel();
    final revision = ++_emojiRevision;
    _rebuild(() {
      _status = null;
      _emojiResults = const [];
      _emojiSelection = 0;
      _emojiUnavailable = false;
      _emojiLoading = !_emojiComposing;
    });
    if (_emojiComposing) return;
    _emojiDelay = Timer(
      query.isEmpty ? Duration.zero : const Duration(milliseconds: 65),
      () => _searchEmoji(query, revision),
    );
  }

  Future<void> _searchEmoji(String query, int revision) async {
    if (!mounted || !_inEmoji || revision != _emojiRevision) return;
    final wantEmoji = _charFilter != .symbols;
    final wantSymbols = _charFilter != .emoji;
    final (emoji, symbols) = await (
      wantEmoji ? _loadCharCatalog(symbols: false) : Future.value(null),
      wantSymbols ? _loadCharCatalog(symbols: true) : Future.value(null),
    ).wait;
    if (!mounted || !_inEmoji || revision != _emojiRevision) return;
    final empty = query.trim().isEmpty;
    List<EmojiResult> find(EmojiCatalog? catalog, List<String> recents) =>
        catalog == null
        ? const []
        : empty
        ? catalog.browse(locale: _emojiLocale, recentIds: recents)
        : catalog.search(query, locale: _emojiLocale);
    final found = [...find(emoji, _recentEmojiIds), ...find(symbols, const [])];
    // "in" is part of most emoji names but is exactly what ∈ is called.
    final results = [
      ...found.where((item) => item.exact),
      ...found.where((item) => !item.exact),
    ];
    // One failed catalog must not hide results from the other.
    final failed =
        (wantEmoji && emoji == null) || (wantSymbols && symbols == null);
    _rebuild(() {
      _emojiCatalog = emoji ?? _emojiCatalog;
      _symbolCatalog = symbols ?? _symbolCatalog;
      _emojiResults = results;
      _emojiLoading = false;
      _emojiUnavailable = failed && results.isEmpty;
    });
  }

  Future<EmojiCatalog?> _loadCharCatalog({required bool symbols}) async {
    final load = symbols
        ? _symbolLoad ??= widget.loadSymbolCatalog()
        : _emojiLoad ??= widget.loadEmojiCatalog();
    try {
      return await load;
    } on Object {
      // Forget the failed load so the next search retries it.
      if (symbols && _symbolLoad == load) _symbolLoad = null;
      if (!symbols && _emojiLoad == load) _emojiLoad = null;
      return null;
    }
  }

  EmojiResult? get _selectedEmoji =>
      _emojiResults.isEmpty ? null : _emojiResults[_emojiSelection];

  bool _hasEmojiVariants(EmojiResult item) =>
      item.kind == .emoji && (_emojiCatalog?.hasVariants(item) ?? false);

  Future<void> _copyEmoji(EmojiResult item, {bool paste = false}) async {
    if (_emojiCopying) return;
    final revision = _emojiRevision;
    final session = _emojiSession;
    final remember = item.kind == .emoji && _emojiPreferences.recents;
    _emojiCopying = true;
    String message;
    var close = false;
    try {
      final durable = await _writePlainText(item.emoji);
      message = l10n.copiedPasteItInTheTargetWindow;
      if (remember) {
        try {
          final ids = await _emojiRecents.record(item.codePoints);
          if (mounted && session == _emojiSession) _showEmojiRecents(ids);
        } on Object {
          // Recording recents cannot invalidate a successful copy.
        }
      }
      if (paste &&
          durable &&
          mounted &&
          revision == _emojiRevision &&
          _canPasteEmoji) {
        try {
          if (await widget.platform.pasteToPreviousWindow()) {
            message = l10n.pastedIntoThePreviousWindow;
          }
        } on Object {
          // Retain the copy and manual paste status if the window disappeared.
        }
      } else {
        // The resident service owns a durable copy, so the window can go.
        close = durable;
      }
    } on Object {
      message = item.kind == .emoji
          ? l10n.couldNotCopyEmoji
          : l10n.couldNotCopySymbol;
    } finally {
      _emojiCopying = false;
    }
    if (close) return _dismiss();
    if (!mounted || !_inEmoji || revision != _emojiRevision) return;
    _rebuild(() => _status = message);
    _searchFocus.requestFocus();
  }

  Future<void> _chooseEmojiVariant(EmojiResult item) async {
    final variants = _emojiCatalog?.variants(item, locale: _emojiLocale);
    if (variants == null || variants.isEmpty) return;
    final revision = _emojiRevision;
    final result = await showEmojiVariants(
      context,
      variants: variants,
      canPaste: _canPasteEmoji,
    );
    if (!mounted || !_inEmoji || revision != _emojiRevision) return;
    if (result != null) await _copyEmoji(result.item, paste: result.paste);
    if (mounted && _inEmoji && revision == _emojiRevision) {
      _searchFocus.requestFocus();
    }
  }

  KeyEventResult _onEmojiKey(
    KeyEvent event, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    required bool meta,
  }) {
    final key = event.logicalKey;
    final s = _shortcuts;
    if (s.matches(
      .cycleFilter,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (event is KeyDownEvent) {
        final filters = _CharFilter.values;
        _setCharFilter(filters[(_charFilter.index + 1) % filters.length]);
      }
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
      if (event is KeyDownEvent) {
        final filters = _CharFilter.values;
        _setCharFilter(filters[(_charFilter.index - 1) % filters.length]);
      }
      return .handled;
    }
    final item = _selectedEmoji;
    if (item == null) return .ignored;
    if (_hasEmojiVariants(item) &&
        s.matches(
          .charactersVariants,
          key,
          ctrl: ctrl,
          shift: shift,
          alt: alt,
          meta: meta,
        )) {
      if (event is KeyDownEvent) unawaited(_chooseEmojiVariant(item));
      return .handled;
    }
    if (s.matches(
      .charactersCopyAndPaste,
      key,
      ctrl: ctrl,
      shift: shift,
      alt: alt,
      meta: meta,
    )) {
      if (!_canPasteEmoji) return .ignored;
      if (event is KeyDownEvent) unawaited(_copyEmoji(item, paste: true));
      return .handled;
    }
    if (!ctrl &&
        !shift &&
        !alt &&
        !meta &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      if (event is KeyDownEvent) unawaited(_copyEmoji(item, paste: false));
      return .handled;
    }
    if (ctrl || shift || alt || meta) return .ignored;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      _rebuild(() {
        _emojiSelection = (_emojiSelection + step).clamp(
          0,
          _emojiResults.length - 1,
        );
        _status = null;
      });
      return .handled;
    }
    return .ignored;
  }

  Widget _emojiBody() {
    final filterKeys = _shortcuts.keycapsOf(.cycleFilter);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 6,
      children: [
        LauncherFilters(
          counts: {for (final filter in _CharFilter.values) filter.label: null},
          selected: _charFilter.label,
          shortcut: filterKeys.isEmpty ? null : RemyaKeyHint(filterKeys),
          onSelected: (label) => _setCharFilter(
            _CharFilter.values.firstWhere((filter) => filter.label == label),
          ),
        ),
        Flexible(
          child: EmojiResults(
            results: _emojiResults,
            selectedIndex: _emojiSelection,
            loading: _emojiLoading,
            unavailable: _emojiUnavailable,
            symbols: _inSymbols,
            onSelected: (index) => _rebuild(() => _emojiSelection = index),
            hasVariants: _hasEmojiVariants,
            onCopy: _copyEmoji,
            onVariants: _chooseEmojiVariant,
          ),
        ),
      ],
    );
  }

  LauncherFooter _emojiFooter({required bool singleLine}) {
    final item = _selectedEmoji;
    final version = _inSymbols ? null : _emojiCatalog?.unicodeVersion;
    final copyPasteKeys = _shortcuts.keycapsOf(.charactersCopyAndPaste);
    final variantsKeys = _shortcuts.keycapsOf(.charactersVariants);
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        if (item != null) RemyaKeyHint(const ['↵'], label: l10n.copy),
        if (item != null && _canPasteEmoji && copyPasteKeys.isNotEmpty)
          RemyaKeyHint(copyPasteKeys, label: l10n.copyAndPaste),
        if (item != null && _hasEmojiVariants(item) && variantsKeys.isNotEmpty)
          RemyaKeyHint(variantsKeys, label: l10n.variants),
        RemyaKeyHint([
          'Esc',
        ], label: _search.text.isEmpty ? l10n.back : l10n.clear),
      ],
      trailing: [
        if (version != null)
          RemyaKeyHint(const [], label: l10n.emojiVersion(version: version)),
      ],
    );
  }
}
