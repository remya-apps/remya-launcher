import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../apps/apps_results.dart';
import '../apps/apps_search_controller.dart';
import '../files/files_controller.dart';
import '../files/files_models.dart';
import '../files/files_results.dart';
import '../web/web_results.dart';
import '../web/web_search_controller.dart';

/// One row of the ranked All list, owned by exactly one search source.
class AllChoice {
  AllChoice.app(AppChoice this.app) : web = null, file = null;
  AllChoice.web(WebChoice this.web) : app = null, file = null;
  AllChoice.file(FileChoice this.file) : app = null, web = null;

  final AppChoice? app;
  final WebChoice? web;
  final FileChoice? file;

  Object get key => app?.id ?? web?.key ?? file!.key;

  /// A typed URL is an explicit target, so it precedes every ranked match.
  bool get isDirect => web?.isDirect ?? false;

  double get score =>
      app?.app?.score ?? web?.item?.score ?? file?.entry?.score ?? 0;
}

/// Merges app, file and page matches into one list ordered by the shared score.
class AllResults extends ChangeNotifier {
  AllResults({required this.apps, required this.web, required this.files}) {
    _sources.addListener(_sourceChanged);
  }

  static const _limit = 12;

  // Files and pages are unbounded, so their weakest matches are only noise.
  static const _minScore = 0.25;

  // Wait for every source briefly so the list does not reorder while settling.
  static const _grace = Duration(milliseconds: 200);
  static const _appsGrace = Duration(seconds: 1);

  final AppsSearchController apps;
  final WebSearchController web;
  final FilesController files;
  late final _sources = Listenable.merge([apps, web, files]);

  List<AllChoice> rows = const [];
  bool showIndexes = false;

  /// Runs once the rows for the query that requested it are available.
  VoidCallback? onSettled;

  String _query = '';
  bool _active = false;
  bool _published = false;
  bool _graceOver = false;
  bool _syncing = false;
  bool _moved = false;
  int _pendingMove = 0;
  Object? _leader;
  Object? _selectedKey;
  Timer? _timer;

  bool get active => _active;
  bool get settled => _published;

  /// Whether the user chose a row instead of accepting the default one.
  bool get moved => _moved;
  AllChoice? get selected =>
      rows.where((row) => row.key == _selectedKey).firstOrNull ??
      rows.firstOrNull;

  /// Must run before the sources update, so their old rows stay in place until
  /// the new ones settle.
  void update({required bool active, required String query}) {
    if (active == _active && query == _query) return;
    _timer?.cancel();
    final clear = !active || !_active;
    _active = active;
    _query = query;
    _published = _graceOver = _moved = false;
    _leader = _selectedKey = onSettled = null;
    _pendingMove = 0;
    if (clear) rows = const [];
    if (active) {
      _timer = Timer(_grace, () {
        _graceOver = true;
        _timer = Timer(_appsGrace - _grace, () => _refresh(force: true));
        _refresh();
      });
    }
    notifyListeners();
  }

  bool get _appsReady => !apps.available || apps.ready || apps.error != null;
  bool get _webCurrent => web.available && web.query == _query;
  bool get _filesCurrent => files.available && files.query == _query;
  bool get _webReady => !web.available || (_webCurrent && !web.loading);
  bool get _filesReady =>
      !files.available ||
      (_filesCurrent && (!files.loading || files.result != null));

  void _sourceChanged() {
    if (!_syncing) _refresh();
  }

  void _refresh({bool force = false}) {
    if (!_active) return;
    if (!_published) {
      if (!force &&
          !(_appsReady && (_graceOver || (_webReady && _filesReady)))) {
        return;
      }
      _published = true;
    }
    if (_appsReady && _webReady && _filesReady) _timer?.cancel();
    final previous = selected;
    rows = _merge();
    _leader ??= rows.firstOrNull?.key;
    // Expanding or collapsing an app moves its own selection between its rows.
    if (previous?.app?.app?.id case final id?
        when apps.selected?.app?.id == id &&
            apps.selected!.id != previous!.key &&
            rows.any((row) => row.key == apps.selected!.id)) {
      _moved = true;
      _selectedKey = apps.selected!.id;
    }
    if (_moved && !rows.any((row) => row.key == _selectedKey)) {
      _selectedKey = rows.firstOrNull?.key;
    }
    if (_pendingMove != 0) {
      final delta = _pendingMove;
      _pendingMove = 0;
      move(delta);
    } else {
      _syncSource();
      notifyListeners();
    }
    final settled = onSettled;
    onSettled = null;
    settled?.call();
  }

  List<AllChoice> _merge() {
    final direct = _webCurrent ? web.layout.direct : null;
    final ranked = [
      if (apps.ready)
        for (final app in apps.apps) AllChoice.app(AppChoice(app)),
      if (_webCurrent)
        for (final page in web.layout.local) AllChoice.web(page),
      if (_filesCurrent)
        for (final file in files.choices) AllChoice.file(file),
    ].where((row) => row.app != null || row.score >= _minScore).toList();
    // List.sort is unstable; keep source order for equal scores.
    final order = {for (final (index, row) in ranked.indexed) row: index};
    ranked.sort((a, b) {
      final score = b.score.compareTo(a.score);
      return score != 0 ? score : order[a]!.compareTo(order[b]!);
    });
    final leader = ranked.indexWhere((row) => row.key == _leader);
    if (leader > 0) ranked.insert(0, ranked.removeAt(leader));
    return [
      if (direct != null) AllChoice.web(direct),
      for (final row in ranked.take(_limit)) ...[
        row,
        if (row.app?.app case final app?
            when apps.expandedId == app.id && app.actionId == null) ...[
          for (final window in app.windows)
            AllChoice.app(AppChoice(app, window: window)),
          for (final action in app.actions)
            AllChoice.app(AppChoice(app, action: action)),
        ],
      ],
    ];
  }

  void select(AllChoice choice) {
    _moved = true;
    _selectedKey = choice.key;
    _syncSource();
    notifyListeners();
  }

  void move(int delta) {
    // The visible rows still belong to the previous query.
    if (!_published) {
      _pendingMove += delta;
      return;
    }
    if (rows.isEmpty) return;
    final index = rows.indexWhere((row) => row.key == selected?.key);
    select(rows[(index + delta).clamp(0, rows.length - 1)]);
  }

  // The source controllers still own the actions for their selected entry.
  void _syncSource() {
    final choice = selected;
    if (choice == null) return;
    _syncing = true;
    if (choice.app case final app?) apps.select(app);
    if (choice.web case final page?) web.select(page);
    if (choice.file case final file?) files.select(file);
    _syncing = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sources.removeListener(_sourceChanged);
    super.dispose();
  }
}

/// Renders the ranked rows with each source's own row widget.
class AllResultsView extends StatefulWidget {
  const AllResultsView(
    this.results, {
    required this.selectionVisible,
    required this.onActivate,
    required this.onActions,
    required this.onDrag,
    super.key,
  });

  final AllResults results;
  final bool selectionVisible;
  final ValueChanged<AllChoice> onActivate;
  final ValueChanged<AllChoice> onActions;
  final void Function(FileEntry) onDrag;

  @override
  State<AllResultsView> createState() => _AllResultsViewState();
}

class _AllResultsViewState extends State<AllResultsView> {
  final _selected = GlobalKey();
  Object? _lastSelection;

  @override
  Widget build(BuildContext context) {
    final results = widget.results;
    final selectedKey = widget.selectionVisible ? results.selected?.key : null;
    if (selectedKey != _lastSelection) {
      _lastSelection = selectedKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_selected.currentContext case final context? when mounted) {
          Scrollable.ensureVisible(
            context,
            alignmentPolicy: .keepVisibleAtStart,
          );
          Scrollable.ensureVisible(context, alignmentPolicy: .keepVisibleAtEnd);
        }
      });
    }
    final indexes = results.showIndexes ? math.min(9, results.rows.length) : 0;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        for (final (index, row) in results.rows.indexed)
          Padding(
            key: row.key == selectedKey ? _selected : ValueKey(row.key),
            padding: const .only(bottom: 2),
            child: _row(
              row,
              selected: row.key == selectedKey,
              indexLabel: index < indexes ? '${index + 1}' : null,
            ),
          ),
      ],
    );
  }

  Widget _row(
    AllChoice row, {
    required bool selected,
    required String? indexLabel,
  }) {
    final results = widget.results;
    void activate() => widget.onActivate(row);
    void actions() => widget.onActions(row);
    if (row.app case final app?) {
      return AppIndent(
        enabled: !app.isParent && app.app!.actionId == null,
        child: AppResultRow(
          results.apps,
          app,
          selected: selected,
          indexLabel: indexLabel,
          onPressed: results.apps.busy ? null : activate,
          onSecondaryTap: app.isParent && !results.apps.busy ? actions : null,
        ),
      );
    }
    if (row.web case final page?) {
      return WebResultRow(
        choice: page,
        query: results._query,
        selected: selected,
        indexLabel: indexLabel,
        favicon: results.web.favicon,
        onPressed: activate,
        onSecondaryTap: page.isSearch ? null : actions,
      );
    }
    final file = row.file!;
    return RemyaDragSource(
      onDrag: file.entry!.completion == null
          ? null
          : () => widget.onDrag(file.entry!),
      child: FileChoiceRow(
        choice: file,
        highlightQuery: results._query,
        selected: selected,
        indexLabel: indexLabel,
        onPressed: activate,
        onSecondaryTap: actions,
      ),
    );
  }
}
