import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import 'launcher_controls.dart';

/// Small, faded `approx.` after a rounded result, so the number reads first.
class LauncherApproximateMark extends TextSpan {
  LauncherApproximateMark(Color color)
    : super(
        text: '  ${l10n.approximate}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: .w400,
          color: color.withValues(alpha: .7),
        ),
      );
}

class LauncherAnswerCard extends StatelessWidget {
  const LauncherAnswerCard({
    required this.expression,
    required this.value,
    required this.unit,
    required this.alternatives,
    this.approximate = false,
    this.selectedAlternative = 0,
    this.onAlternativeSelected,
    this.onCopy,
    this.details = const [],
    super.key,
  });

  final String expression;
  final String value;
  final String unit;
  final List<String> alternatives;

  /// Marks a rounded [value] after its unit.
  final bool approximate;
  final int selectedAlternative;
  final ValueChanged<int>? onAlternativeSelected;
  final VoidCallback? onCopy;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.primaryContainer,
      borderRadius: .circular(28),
      child: Padding(
        padding: const .symmetric(horizontal: 24, vertical: 20),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onPrimaryContainer),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 10,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      expression,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  if (onCopy != null)
                    InkWell(
                      onTap: onCopy,
                      borderRadius: .circular(6),
                      child: Row(
                        spacing: 6,
                        children: [
                          Text(l10n.copy, style: const TextStyle(fontSize: 12)),
                          const RemyaKeycap('↵'),
                        ],
                      ),
                    ),
                ],
              ),
              Text.rich(
                TextSpan(
                  text: value,
                  children: [
                    TextSpan(
                      text: unit.isEmpty ? '' : ' $unit',
                      style: const TextStyle(fontSize: 18, fontWeight: .w500),
                    ),
                    if (approximate)
                      LauncherApproximateMark(colors.onPrimaryContainer),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 44,
                  height: 52 / 44,
                  fontWeight: .w700,
                ),
              ),
              ...details,
              if (alternatives.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (index, label) in alternatives.indexed)
                      _AnswerOption(
                        label: label,
                        selected: index == selectedAlternative,
                        onPressed: onAlternativeSelected == null
                            ? null
                            : () => onAlternativeSelected!(index),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.selected,
    this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(selected ? 8 : 14),
      side: selected ? .none : BorderSide(color: colors.onPrimaryContainer),
    );
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? colors.onPrimaryContainer : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: Padding(
            padding: .symmetric(horizontal: selected ? 12 : 13),
            child: SizedBox(
              height: 28,
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: .w500,
                    color: selected
                        ? colors.primaryContainer
                        : colors.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LauncherAction {
  const LauncherAction(
    this.label,
    this.icon,
    this.keys, {
    this.destructive = false,
    this.onPressed,
  });

  final String label;
  final LauncherIconName icon;
  final List<String> keys;
  final bool destructive;
  final VoidCallback? onPressed;
}

class LauncherActionsMenu extends StatelessWidget {
  const LauncherActionsMenu({
    required this.title,
    required this.actions,
    this.selectedIndex = 0,
    this.filter,
    super.key,
  });

  final String title;
  final List<LauncherAction> actions;
  final int selectedIndex;
  final Widget? filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: .circular(24),
      child: Padding(
        padding: const .all(8),
        child: Column(
          mainAxisSize: .min,
          spacing: 2,
          children: [
            Padding(
              padding: const .only(left: 12, right: 8, top: 8, bottom: 8),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child:
                        filter ??
                        Text(
                          title,
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 16 / 13,
                            fontWeight: .w600,
                          ),
                        ),
                  ),
                  Text(
                    l10n.typeToFilterLower,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            for (final (index, action) in actions.indexed) ...[
              if (action.destructive &&
                  (index == 0 || !actions[index - 1].destructive))
                Divider(height: 6, color: colors.outlineVariant),
              LauncherActionVisibility(
                selected: index == selectedIndex,
                child: _ActionRow(action, selected: index == selectedIndex),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LauncherActionVisibility extends StatefulWidget {
  const LauncherActionVisibility({
    required this.selected,
    required this.child,
    super.key,
  });

  final bool selected;
  final Widget child;

  @override
  State<LauncherActionVisibility> createState() =>
      _LauncherActionVisibilityState();
}

class _LauncherActionVisibilityState extends State<LauncherActionVisibility> {
  @override
  void didUpdateWidget(covariant LauncherActionVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected || !widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.selected) return;
      Scrollable.ensureVisible(context, alignmentPolicy: .keepVisibleAtStart);
      Scrollable.ensureVisible(context, alignmentPolicy: .keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ActionRow extends StatelessWidget {
  const _ActionRow(this.action, {required this.selected});

  final LauncherAction action;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = action.destructive
        ? colors.error
        : selected
        ? colors.onSecondaryContainer
        : colors.onSurface;
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(selected ? 12 : 20),
    );
    return Semantics(
      selected: selected,
      child: Material(
        shape: shape,
        color: selected ? colors.secondaryContainer : Colors.transparent,
        child: InkWell(
          customBorder: shape,
          onTap: action.onPressed,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const .only(left: 12, right: 8),
              child: Row(
                spacing: 10,
                children: [
                  LauncherIcon(
                    action.icon,
                    size: 18,
                    color: action.destructive || selected ? foreground : null,
                  ),
                  Expanded(
                    child: Text(
                      action.label,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 14,
                        fontWeight: .w500,
                      ),
                    ),
                  ),
                  for (final key in action.keys) RemyaKeycap(key),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
