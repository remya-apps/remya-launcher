import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_results.dart';
import 'web_client.dart';

enum _ChoiceKind { direct, frequent, recent, bookmark, history, search }

class WebChoice {
  WebChoice._(this._kind, this.item, {String? directUrl})
    : url = directUrl ?? item!.url;

  final _ChoiceKind _kind;
  final WebResult? item;
  final String url;

  String get key => '${_kind.name}:${entryId ?? url}';
  String? get entryId => isDirect ? null : item?.entryId;
  String get title => isDirect ? _displayUrl(url) : item!.title;
  String get hostname => item?.hostname.isNotEmpty == true
      ? item!.hostname
      : Uri.tryParse(url)?.host ?? '';
  String? get engineId => item?.engineId;
  bool get isDirect => _kind == .direct;
  bool get isSearch => _kind == .search;
  List<String> get profileIds => [
    for (final source in item?.sources ?? const <WebSource>[]) source.profileId,
  ];
}

class WebResultLayout {
  WebResultLayout(
    this.result, {
    required this.query,
    this.engine,
    this.engines = const [],
    this.compact = false,
  }) {
    final directUrl = result?.input.directNavigationTarget;
    final empty = query.trim().isEmpty && engine == null;
    _groups = {
      for (final group in result?.groups ?? const <WebGroup>[])
        group.kind: group.items,
    };
    pages = empty
        ? const []
        : [
            for (final item in _groups['pages'] ?? const <WebResult>[])
              WebChoice._(item.bookmarked ? .bookmark : .history, item),
          ];
    direct = directUrl == null
        ? null
        : WebChoice._(
            .direct,
            pages.where((choice) => choice.url == directUrl).firstOrNull?.item,
            directUrl: directUrl,
          );
    final seen = <String>{?directUrl};
    local = compact
        ? pages.where((choice) => seen.add(choice.url)).toList()
        : const [];
    frequent = !compact && empty
        ? [
            for (final item in (result?.frequentSites ?? const []).take(6))
              WebChoice._(.frequent, item),
          ]
        : const [];
    recent = !compact && empty
        ? [
            for (final item in result?.recent ?? const <WebResult>[])
              WebChoice._(.recent, item),
          ]
        : const [];
    final suggestions = compact || empty
        ? const <WebChoice>[]
        : [
            for (final item in _groups['search'] ?? const <WebResult>[])
              WebChoice._(.search, item),
          ];
    primaryEngine = engine == null
        ? null
        : suggestions
              .where((choice) => choice.engineId == engine!.engineId)
              .firstOrNull;
    otherEngines = suggestions
        .where((choice) => choice != primaryEngine)
        .toList();
    choices = compact
        ? [?direct, ...local]
        : [
            ...frequent,
            ...recent,
            ?direct,
            ?primaryEngine,
            ...pages,
            ...otherEngines,
          ];
  }

  final WebSearchResult? result;
  final String query;
  final WebEngine? engine;
  final List<WebEngine> engines;
  final bool compact;
  late final Map<String, List<WebResult>> _groups;

  late final WebChoice? direct;
  late final WebChoice? primaryEngine;
  late final List<WebChoice> local, frequent, recent, otherEngines, choices;
  late final List<WebChoice> pages;

  String get _matchQuery => result?.input.query ?? query;
}

typedef _Block = (double height, List<String> keys, Widget Function() build);

class WebResults extends StatefulWidget {
  const WebResults({
    required this.layout,
    required this.selectedKey,
    required this.onOpen,
    required this.onSelect,
    required this.favicon,
    required this.tileColumns,
    this.onSettings,
    this.onActions,
    this.loading = false,
    this.error,
    this.onRetry,
    this.scrollable = true,
    super.key,
  });

  final WebResultLayout layout;
  final String? selectedKey;
  final ValueChanged<WebChoice> onOpen;
  final ValueChanged<WebChoice> onSelect;
  final Future<Uint8List?> Function(WebChoice) favicon;
  final int tileColumns;
  final VoidCallback? onSettings;
  final ValueChanged<WebChoice>? onActions;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final bool scrollable;

  @override
  State<WebResults> createState() => _WebResultsState();
}

class _WebResultsState extends State<WebResults> {
  final _scroll = ScrollController();
  final _selected = GlobalKey();
  (String?, int)? _lastSelection;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  VoidCallback? _actionsFor(WebChoice choice) {
    final onActions = widget.onActions;
    return onActions == null || choice.isSearch
        ? null
        : () => onActions(choice);
  }

  void _open(WebChoice choice) {
    widget.onSelect(choice);
    widget.onOpen(choice);
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    if (widget.error case final error? when !layout.compact) {
      return _message(error, l10n.retry, widget.onRetry);
    }
    if (!layout.compact && widget.loading && layout.result == null) {
      return LinearProgressIndicator(semanticsLabel: l10n.loadingWebResults);
    }
    final blocks = <_Block>[];
    void header(String label, {int height = 26, Widget? trailing}) {
      blocks.add((
        height.toDouble(),
        const [],
        () => LauncherSectionHeader(
          label,
          height: height.toDouble(),
          trailing: trailing,
        ),
      ));
    }

    void row(WebChoice choice, {int? shortcut}) {
      final selected = choice.key == widget.selectedKey;
      blocks.add((
        58,
        [choice.key],
        () => WebResultRow(
          key: !widget.scrollable && selected
              ? _selected
              : ValueKey(choice.key),
          choice: choice,
          query: layout._matchQuery,
          engine: layout.engines
              .where((engine) => engine.engineId == choice.engineId)
              .firstOrNull,
          primaryEngine: choice == layout.primaryEngine,
          defaultEngine:
              choice == layout.otherEngines.firstOrNull &&
              layout.engine == null,
          scopedEngine: layout.engine != null,
          indexLabel: shortcut == null ? null : '$shortcut',
          selected: selected,
          favicon: widget.favicon,
          onPressed: () => _open(choice),
          onSecondaryTap: _actionsFor(choice),
        ),
      ));
    }

    if (layout.result?.enabledProfileCount == 0 && widget.onSettings != null) {
      blocks.add((
        56,
        const [],
        () => _message(
          l10n.browserHistoryIsOff,
          l10n.webSettings,
          widget.onSettings,
        ),
      ));
    }
    if (layout.compact) {
      layout.choices.forEach(row);
      return _buildList(blocks);
    }

    final frequent = layout.frequent;
    if (frequent.isNotEmpty) {
      header(
        l10n.frequentSitesHeading,
        height: 32,
        trailing: Row(
          spacing: 4,
          children: [
            const _Meta('Alt +'),
            const RemyaKeycap('1'),
            if (frequent.length > 1) ...[
              const _Meta('…'),
              RemyaKeycap('${frequent.length}'),
            ],
          ],
        ),
      );
      final columns = widget.tileColumns.clamp(1, 6);
      for (var start = 0; start < frequent.length; start += columns) {
        final first = start;
        final tiles = frequent.skip(start).take(columns).toList();
        blocks.add((
          96,
          [for (final tile in tiles) tile.key],
          () => Padding(
            padding: const .fromLTRB(4, 8, 4, 0),
            child: Row(
              spacing: 8,
              children: [
                for (var index = 0; index < columns; index++)
                  Expanded(
                    child: index >= tiles.length
                        ? const SizedBox.shrink()
                        : _frequentTile(tiles[index], first + index + 1),
                  ),
              ],
            ),
          ),
        ));
      }
    }
    if (layout.recent.isNotEmpty) {
      header(
        l10n.recentHeading,
        height: 32,
        trailing: RemyaKeyHint(const ['⇧', 'Del'], label: l10n.hideLabel),
      );
      for (final choice in layout.recent) {
        row(choice);
      }
    }
    if (layout.direct case final direct?) row(direct);
    if (layout.primaryEngine case final primary?) {
      final engine = layout.engine!;
      header(
        l10n.searchEngineHeading(engine: engine.label.toUpperCase()),
        trailing: _Meta(l10n.keywordMeta(keyword: engine.keyword)),
      );
      row(primary);
    }
    final pages = layout.pages;
    if (pages.isNotEmpty) {
      final host = layout.direct?.hostname;
      final onSite =
          host != null &&
          host.isNotEmpty &&
          pages.every((choice) => choice.hostname == host);
      final engineHost = layout.engine?.hostname ?? '';
      header(
        engineHost.isNotEmpty
            ? l10n.pagesOnHost(host: engineHost)
            : onSite
            ? l10n.onHost(host: host)
            : l10n.bookmarksHistoryHeading,
        trailing: layout.engine == null && onSite
            ? RemyaKeyHint(const ['Tab'], label: l10n.searchThisSite)
            : null,
      );
      for (final choice in pages) {
        row(choice);
      }
    }
    final other = layout.otherEngines;
    if (other.isNotEmpty) {
      final shortcuts = other.length.clamp(1, 6);
      header(
        layout.engine == null ? l10n.searchHeading : l10n.otherEnginesHeading,
        height: 32,
        trailing: layout.engine == null
            ? const RemyaKeyHint(['Ctrl', '↵'])
            : RemyaKeyHint(['Alt', shortcuts == 1 ? '1' : '1–$shortcuts']),
      );
      for (final (index, choice) in other.indexed) {
        row(
          choice,
          shortcut: layout.engine != null && index < shortcuts
              ? index + 1
              : null,
        );
      }
    }
    if (blocks.isEmpty) {
      return layout.result?.stale == true
          ? LinearProgressIndicator(
              semanticsLabel: l10n.indexingBrowserProfiles,
            )
          : layout.engine != null
          ? _message(
              l10n.typeAQueryToSearch(engine: layout.engine!.label),
              '',
              null,
            )
          : _message(
              l10n.noRecentPagesOrBookmarks,
              l10n.webSettings,
              widget.onSettings,
            );
    }
    return _buildList(blocks);
  }

  Widget _frequentTile(WebChoice choice, int index) {
    final selected = choice.key == widget.selectedKey;
    return LauncherPinnedTile(
      key: !widget.scrollable && selected ? _selected : ValueKey(choice.key),
      label: choice.title,
      icon: _WebFavicon(choice: choice, favicon: widget.favicon, size: 36),
      shortcut: '$index',
      selected: selected,
      onPressed: () => _open(choice),
      onSecondaryTap: _actionsFor(choice),
    );
  }

  Widget _buildList(List<_Block> blocks) {
    final selectedKey = widget.selectedKey;
    final index = blocks.indexWhere((block) => block.$2.contains(selectedKey));
    final selection = (selectedKey, index);
    if (selection != _lastSelection) {
      final upward = index < (_lastSelection?.$2 ?? -1);
      _lastSelection = selection;
      if (index >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _lastSelection != selection) return;
          if (!widget.scrollable) {
            if (_selected.currentContext case final context?) {
              Scrollable.ensureVisible(
                context,
                alignmentPolicy: upward
                    ? .keepVisibleAtStart
                    : .keepVisibleAtEnd,
              );
            }
            return;
          }
          if (!_scroll.hasClients) return;
          final top = blocks
              .take(index)
              .fold(0.0, (sum, block) => sum + block.$1);
          final position = _scroll.position;
          final bottom = top + blocks[index].$1;
          if (top < position.pixels ||
              bottom > position.pixels + position.viewportDimension) {
            final target = top < position.pixels
                ? top
                : bottom - position.viewportDimension;
            _scroll.jumpTo(target.clamp(0.0, position.maxScrollExtent));
          }
        });
      }
    }
    if (!widget.scrollable) {
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final (height, _, build) in blocks)
            SizedBox(height: height, child: build()),
        ],
      );
    }
    return SizedBox(
      height: blocks.fold<double>(0, (sum, block) => sum + block.$1),
      child: ListView.builder(
        controller: _scroll,
        padding: .zero,
        itemCount: blocks.length,
        itemExtentBuilder: (index, _) => blocks[index].$1,
        itemBuilder: (_, index) => blocks[index].$3(),
      ),
    );
  }

  Widget _message(String message, String action, VoidCallback? onPressed) =>
      Padding(
        padding: const .all(12),
        child: Row(
          spacing: 8,
          children: [
            Expanded(child: Text(message)),
            if (onPressed != null)
              TextButton(onPressed: onPressed, child: Text(action)),
          ],
        ),
      );
}

class WebResultRow extends StatelessWidget {
  const WebResultRow({
    required this.choice,
    required this.query,
    required this.selected,
    required this.favicon,
    required this.onPressed,
    this.onSecondaryTap,
    this.engine,
    this.primaryEngine = false,
    this.defaultEngine = false,
    this.scopedEngine = false,
    this.indexLabel,
    super.key,
  });

  final WebChoice choice;
  final String query;
  final WebEngine? engine;
  final bool primaryEngine;
  final bool defaultEngine;
  final bool scopedEngine;
  final String? indexLabel;
  final bool selected;
  final Future<Uint8List?> Function(WebChoice) favicon;
  final VoidCallback onPressed;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final url = _displayUrl(choice.url);
    final item = choice.item;
    final keyword = engine?.keyword;
    final visited = _timeAgo(item?.lastVisitedMs);
    final subtitle = switch (choice._kind) {
      .bookmark => [
        url,
        l10n.bookmarks,
        if (item!.folderPath.isNotEmpty) item.folderPath.join(' › '),
      ].join(' · '),
      .direct => [
        Uri.tryParse(choice.url)?.scheme == 'http' ? 'http://' : 'https://',
        if (item != null && item.visitedCount > 0)
          l10n.visitedTimes(count: item.visitedCount),
        ?visited,
      ].join(' · '),
      .search when primaryEngine => url,
      .search when defaultEngine => l10n.defaultEngine,
      .search when keyword != null =>
        scopedEngine
            ? l10n.keywordNamed(keyword: keyword)
            : l10n.keywordOrType(keyword: keyword, example: '$keyword $query'),
      _ => url,
    };
    final meta = switch (choice._kind) {
      .recent => visited,
      .history when (item?.visitedCount ?? 0) > 1 => l10n.visitCount(
        count: item!.visitedCount,
      ),
      .history => visited,
      .search when !defaultEngine && !primaryEngine => keyword,
      _ => null,
    };
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const .only(bottom: 2),
      child: LauncherResultRow(
        title: choice.isSearch
            ? TextSpan(text: choice.title)
            : launcherHighlight(choice.title, query, accent),
        subtitle: subtitle,
        subtitleSpan: choice._kind == .history
            ? launcherHighlight(subtitle, query, accent)
            : null,
        leading: switch (choice._kind) {
          .direct => const LauncherCommandTile.symbol(.openNew),
          .search => const LauncherCommandTile.symbol(.search),
          _ => _WebFavicon(choice: choice, favicon: favicon),
        },
        trailing: selected
            ? Row(
                mainAxisSize: .min,
                spacing: 6,
                children: [
                  if (indexLabel case final label?) RemyaKeycap(label),
                  _Meta(choice.isSearch ? l10n.search : l10n.open),
                  const RemyaKeycap('↵'),
                ],
              )
            : indexLabel != null
            ? RemyaKeycap(indexLabel!)
            : meta == null
            ? null
            : _Meta(meta),
        selected: selected,
        onPressed: onPressed,
        onSecondaryTap: onSecondaryTap,
      ),
    );
  }
}

/// A favicon framed by a circle, the shape that marks web pages in result
/// lists. Favicons are drawn at 16 or 24 px so low-res bitmaps stay crisp.
class _WebFavicon extends StatefulWidget {
  const _WebFavicon({
    required this.choice,
    required this.favicon,
    this.size = 40,
  });

  final WebChoice choice;
  final Future<Uint8List?> Function(WebChoice) favicon;
  final double size;

  @override
  State<_WebFavicon> createState() => _WebFaviconState();
}

class _WebFaviconState extends State<_WebFavicon> {
  Future<Uint8List?>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_WebFavicon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.choice.item != oldWidget.choice.item) _load();
  }

  void _load() {
    final choice = widget.choice;
    _bytes = choice.profileIds.isEmpty ? null : widget.favicon(choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final choice = widget.choice;
    final fallbackText = choice.item?.favicon.fallbackText;
    final name = fallbackText == null || fallbackText.isEmpty
        ? choice.title
        : fallbackText;
    final fallback = Text(
      (name.trim().characters.firstOrNull ?? '?').toUpperCase(),
      style: theme.textTheme.labelLargeEmphasized?.copyWith(
        color: colors.onSurfaceVariant,
      ),
    );
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: Container(
        width: widget.size,
        height: widget.size,
        alignment: .center,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          shape: .circle,
        ),
        child: FutureBuilder<Uint8List?>(
          future: _bytes,
          builder: (_, snapshot) {
            final bytes = snapshot.connectionState == .done
                ? snapshot.data
                : null;
            if (bytes == null) return fallback;
            final extent = webFaviconExtent(bytes, dpr);
            return Image.memory(
              bytes,
              width: extent,
              height: extent,
              fit: .contain,
              // Upscaling a tiny bitmap by an integer factor stays crisp only
              // without interpolation.
              filterQuality: _pngWidth(bytes) < extent * dpr ? .none : .medium,
              errorBuilder: (_, _, _) => fallback,
            );
          },
        ),
      ),
    );
  }
}

/// The size to draw a favicon at: 24 when the bitmap has enough pixels for it
/// at [devicePixelRatio], else 16. Never a fractional upscale of small icons.
@visibleForTesting
double webFaviconExtent(Uint8List png, double devicePixelRatio) =>
    _pngWidth(png) >= 24 * devicePixelRatio ? 24 : 16;

// The web service always returns PNG; its IHDR width sits at bytes 16..19.
int _pngWidth(Uint8List bytes) =>
    bytes.length >= 24 && bytes[0] == 0x89 && bytes[1] == 0x50
    ? ByteData.sublistView(bytes, 16, 20).getUint32(0)
    : 0;

class _Meta extends StatelessWidget {
  const _Meta(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: .ellipsis,
    style: Theme.of(context).textTheme.bodySmall,
  );
}

String _displayUrl(String url) => url.replaceFirst(RegExp(r'^https?://'), '');

String? _timeAgo(int? millis) {
  if (millis == null || millis <= 0 || millis > 8640000000000000) return null;
  final time = DateTime.fromMillisecondsSinceEpoch(millis);
  final elapsed = DateTime.now().difference(time);
  return switch (elapsed.inMinutes) {
    < 1 => l10n.justNow,
    < 60 => l10n.minutesAgo(count: elapsed.inMinutes),
    < 1440 => l10n.hoursAgo(count: elapsed.inHours),
    < 2880 => l10n.yesterday,
    < 10080 => l10n.daysAgo(count: elapsed.inDays),
    < 20160 => l10n.lastWeek,
    _ =>
      '${time.year}-${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}',
  };
}
