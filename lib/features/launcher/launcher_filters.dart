import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import 'launcher_controls.dart';
import 'launcher_details.dart';

class LauncherFilters extends StatelessWidget {
  const LauncherFilters({
    required this.counts,
    required this.selected,
    this.icons = const {},
    this.detected,
    this.shortcut,
    this.onSelected,
    super.key,
  });

  final Map<String, int?> counts;
  final Map<String, LauncherIconName> icons;

  /// Filter that an automatic selection currently resolves to.
  final String? detected;
  final RemyaKeyHint? shortcut;
  final String selected;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .only(left: 8, right: 8, top: 4),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: .horizontal,
              child: Row(
                spacing: 2,
                children: [
                  for (final entry in counts.entries)
                    LauncherActionVisibility(
                      selected: entry.key == selected,
                      child: _FilterChip(
                        label: entry.key,
                        icon: icons[entry.key],
                        count: entry.value,
                        selected: entry.key == selected,
                        detected: entry.key == detected,
                        onPressed: onSelected == null
                            ? null
                            : () => onSelected!(entry.key),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ?shortcut,
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.detected,
    this.onPressed,
  });

  final String label;
  final LauncherIconName? icon;
  final int? count;
  final bool selected;
  final bool detected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final shape = RoundedRectangleBorder(borderRadius: .circular(14));
    final foreground = detected
        ? colors.primary
        : selected
        ? colors.onSurface
        : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      hint: detected ? l10n.detected : null,
      child: Material(
        color: selected ? colors.surfaceContainerHighest : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: Padding(
            padding: .only(left: icon == null ? 10 : 8, right: 10),
            child: SizedBox(
              height: 28,
              child: Row(
                mainAxisSize: .min,
                spacing: 4,
                children: [
                  if (icon case final icon?)
                    LauncherIcon(icon, size: 16, color: foreground),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: label,
                          style: TextStyle(
                            color: foreground,
                            fontWeight: .w500,
                          ),
                        ),
                        if (count != null) TextSpan(text: '  $count'),
                      ],
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
