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
    this.width,
    this.onScopeSelected,
    this.enabledScopes,
    this.scrollBody = true,
    this.onOverlay = false,
    this.compact = false,
    this.actions,
    this.actionsWidth = 300,
    super.key,
  });

  final LauncherSearchField search;
  final LauncherScope scope;
  final Widget body;
  final LauncherFooter footer;
  final double? width;
  final ValueChanged<LauncherScope>? onScopeSelected;
  final Set<LauncherScope>? enabledScopes;
  final bool scrollBody;
  final bool onOverlay;
  final bool compact;
  final Widget? actions;
  final double actionsWidth;

  /// Panel width while the actions sidebar is open, matching the Files preview.
  static const actionsPanelWidth = 880.0;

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
            child: switch (actions) {
              null => results,
              final actions => Row(
                crossAxisAlignment: .start,
                spacing: 8,
                children: [
                  Expanded(child: results),
                  SizedBox(
                    width: actionsWidth,
                    child: SingleChildScrollView(child: actions),
                  ),
                ],
              ),
            },
          ),
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          footer,
        ],
      ),
    );
    final preferredWidth = (scopeStrip.preferredWidth(context) + 2 * padding)
        .ceilToDouble();
    return SizedBox(
      width:
          width ??
          (actions == null
              ? preferredWidth
              : max(preferredWidth, actionsPanelWidth)),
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
    required this.previewWidth,
    super.key,
  });

  final Widget results;
  final Widget preview;
  final double previewWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < previewWidth + 330) {
        return Column(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [results, preview],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            Expanded(child: results),
            SizedBox(width: previewWidth, child: preview),
          ],
        ),
      );
    },
  );
}
