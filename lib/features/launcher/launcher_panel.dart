import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import 'launcher_controls.dart';

class LauncherPanel extends StatelessWidget {
  const LauncherPanel({
    required this.search,
    required this.scope,
    required this.body,
    required this.footer,
    this.wide = false,
    this.onScopeSelected,
    this.enabledScopes,
    this.scrollBody = true,
    this.onOverlay = false,
    this.compact = false,
    this.preview,
    this.actions,
    super.key,
  });

  final LauncherSearchField search;
  final LauncherScope scope;
  final Widget body;
  final LauncherFooter footer;
  final bool wide;
  final ValueChanged<LauncherScope>? onScopeSelected;
  final Set<LauncherScope>? enabledScopes;
  final bool scrollBody;
  final bool onOverlay;
  final bool compact;
  final Widget? preview;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(compact ? 22 : 32);
    final outline = BorderSide(color: colors.surfaceContainerHighest);
    final shadow = Colors.black.withValues(alpha: .4);
    final padding = compact ? 8.0 : 13.0;
    final scopeStrip = _ScopeStrip(
      selected: scope,
      onSelected: onScopeSelected,
      enabledScopes: enabledScopes,
      compact: compact,
    );
    final results = scrollBody ? SingleChildScrollView(child: body) : body;
    final menu = actions;
    final sidebar = menu == null
        ? preview
        : SingleChildScrollView(primary: false, child: menu);
    final contents = Padding(
      padding: .all(padding),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: compact ? 5 : 8,
        children: [
          search,
          scopeStrip,
          Flexible(
            child: sidebar == null
                ? results
                : _LauncherPaneBody(
                    results: results,
                    sidebar: sidebar,
                    stackOnNarrow: menu != null,
                  ),
          ),
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          footer,
        ],
      ),
    );
    final preferredWidth = (scopeStrip.preferredWidth(context) + 2 * padding)
        .ceilToDouble();
    return SizedBox(
      width: wide || sidebar != null
          ? max(preferredWidth, LauncherSplitBody.panelWidth)
          : preferredWidth,
      child: onOverlay
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                border: Border.fromBorderSide(outline),
                borderRadius: radius,
                boxShadow: [BoxShadow(color: shadow, blurRadius: 24)],
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Material(type: .transparency, child: contents),
              ),
            )
          : Material(
              color: colors.surfaceContainer,
              shadowColor: shadow,
              elevation: 16,
              clipBehavior: .antiAlias,
              shape: RoundedRectangleBorder(
                side: outline,
                borderRadius: radius,
              ),
              child: contents,
            ),
    );
  }
}

class _LauncherPaneBody extends StatelessWidget {
  const _LauncherPaneBody({
    required this.results,
    required this.sidebar,
    required this.stackOnNarrow,
  });

  final Widget results;
  final Widget sidebar;
  final bool stackOnNarrow;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth < LauncherSplitBody.minSplitWidth;
      if (narrow && !stackOnNarrow) return results;

      // The viewport owns the height of both panes so each can scroll all the
      // way to the footer, including when actions replace a file preview.
      return SizedBox(
        height: constraints.constrainHeight(448),
        child: narrow
            ? Column(
                crossAxisAlignment: .stretch,
                spacing: LauncherSplitBody.gap,
                children: [
                  Expanded(child: results),
                  Expanded(child: sidebar),
                ],
              )
            : LauncherSplitBody.sideBySide(
                width: constraints.maxWidth,
                results: results,
                sidebar: sidebar,
              ),
      );
    },
  );
}

class _ScopeStrip extends StatelessWidget {
  const _ScopeStrip({
    required this.selected,
    this.onSelected,
    this.enabledScopes,
    required this.compact,
  });

  final LauncherScope selected;
  final ValueChanged<LauncherScope>? onSelected;
  final Set<LauncherScope>? enabledScopes;
  final bool compact;

  static const _padding = 4.0;
  static const _spacing = 6.0;

  List<LauncherScopeChip> get _chips => [
    for (final scope in LauncherScope.values)
      if (scope == selected ||
          enabledScopes == null ||
          (scope != .actions && !compact) ||
          enabledScopes!.contains(scope))
        LauncherScopeChip(
          scope: scope,
          selected: scope == selected,
          onPressed:
              onSelected != null && (enabledScopes?.contains(scope) ?? true)
              ? () => onSelected!(scope)
              : null,
        ),
  ];

  double preferredWidth(BuildContext context) {
    final chips = _chips;
    return chips.fold(
      2 * _padding + _spacing * (chips.length - 1),
      (width, chip) => width + chip.preferredWidth(context),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: .horizontal,
    padding: const .symmetric(horizontal: _padding),
    child: Row(spacing: _spacing, children: _chips),
  );
}

class LauncherFooter extends StatelessWidget {
  const LauncherFooter({
    required this.leading,
    this.trailing = const [],
    this.singleLine = false,
    super.key,
  });

  final List<RemyaKeyHint> leading;
  final List<Widget> trailing;
  final bool singleLine;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(left: 12, right: 12, bottom: 2),
    child: singleLine
        ? SingleChildScrollView(
            scrollDirection: .horizontal,
            child: Row(spacing: 10, children: [...leading, ...trailing]),
          )
        : Wrap(
            alignment: .spaceBetween,
            spacing: 16,
            runSpacing: 6,
            children: [
              Wrap(spacing: 16, runSpacing: 6, children: leading),
              if (trailing.isNotEmpty)
                Wrap(spacing: 16, runSpacing: 6, children: trailing),
            ],
          ),
  );
}

class LauncherSplitBody extends StatelessWidget {
  const LauncherSplitBody({
    required this.results,
    required this.preview,
    super.key,
  });

  static const panelWidth = 960.0;
  static const gap = 8.0;
  static const minSplitWidth = 550.0;

  static double sidebarWidthFor(double width) => min(344.0, width - gap - 300);

  static Widget sideBySide({
    required double width,
    required Widget results,
    required Widget sidebar,
  }) => Row(
    crossAxisAlignment: .stretch,
    spacing: gap,
    children: [
      Expanded(child: results),
      SizedBox(width: sidebarWidthFor(width), child: sidebar),
    ],
  );

  final Widget results;
  final Widget preview;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < minSplitWidth) {
        return Column(
          crossAxisAlignment: .stretch,
          spacing: gap,
          children: [results, preview],
        );
      }
      return IntrinsicHeight(
        child: sideBySide(
          width: constraints.maxWidth,
          results: results,
          sidebar: preview,
        ),
      );
    },
  );
}
