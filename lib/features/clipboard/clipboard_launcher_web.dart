part of 'clipboard_launcher.dart';

extension _WebLauncher on _ClipboardLauncherState {
  Widget? _webSearchHint(BuildContext context) {
    if (_web.completionSuffix(_search.text) != null) {
      return RemyaKeyHint(const ['→'], label: l10n.acceptLower);
    }
    if (_web.engine != null && _search.text.isEmpty) {
      return RemyaKeyHint(const ['⌫'], label: l10n.removeEngine);
    }
    final result = _web.result;
    if (result == null) return null;
    final browsers = result.sourceSummary
        .map((source) => source.label)
        .join(', ');
    final count = result.matchedCount;
    final label = [
      if (browsers.isNotEmpty) browsers,
      if (_search.text.isNotEmpty) l10n.matchCount(count: count),
    ].join(' · ');
    return label.isEmpty
        ? null
        : ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              label,
              overflow: .ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
  }

  void _openWebActions(WebChoice choice) {
    _closeFilesMenu(restoreFocus: false);
    _apps.closeMenu();
    _web.select(choice);
    unawaited(_web.openMenu(choice));
  }

  Widget _webBody() => WebResults(
    layout: _web.layout,
    selectedKey: _inWeb || _webActiveInAll ? _web.selected?.key : null,
    onOpen: (choice) => unawaited(_web.open(choice)),
    onSelect: _web.select,
    onActions: _openWebActions,
    favicon: _web.favicon,
    tileColumns: _tileColumns,
    onSettings: () => unawaited(_web.openSettings()),
    loading: _web.loading,
    error: _web.error,
    onRetry: _web.retry,
    scrollable: false,
  );

  Future<bool> _confirmWebForget(WebChoice choice, bool site) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(site ? l10n.hideThisSite : l10n.hideThisPage),
        content: Text(
          site
              ? l10n.siteWillBeHidden(site: choice.hostname)
              : l10n.thisPageWillBeHiddenInLauncher,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.hideLabel),
          ),
        ],
      ),
    );
    if (mounted) _searchFocus.requestFocus();
    return confirmed == true;
  }

  Future<void> _showWebEngines() async {
    await _web.loadEngines();
    if (!mounted || !_inWeb) return;
    final engine = await showDialog<WebEngine>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.webSearchKeywords),
        children: [
          for (final engine in _web.engines)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, engine),
              child: Row(
                spacing: 12,
                children: [RemyaKeycap(engine.keyword), Text(engine.label)],
              ),
            ),
          if (_web.engines.isEmpty)
            Padding(
              padding: const .all(16),
              child: Text(l10n.searchEnginesAreUnavailable),
            ),
        ],
      ),
    );
    if (!mounted || !_inWeb) return;
    if (engine != null) _setScope(.web, initialQuery: '', webEngine: engine);
    _searchFocus.requestFocus();
  }
}
