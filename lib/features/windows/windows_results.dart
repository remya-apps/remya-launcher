import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../apps/apps_icon.dart';
import '../launcher/launcher_panel.dart';
import '../launcher/launcher_results.dart';
import 'windows_controller.dart';

class WindowsResults extends StatelessWidget {
  const WindowsResults(this.controller, {super.key});

  final WindowsController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.error case final error?) {
      return Padding(
        padding: const .all(12),
        child: Row(
          spacing: 8,
          children: [
            Expanded(child: Text(error)),
            TextButton(onPressed: c.retry, child: Text(l10n.retry)),
          ],
        ),
      );
    }
    if (!c.ready && c.windows.isEmpty) {
      return LinearProgressIndicator(semanticsLabel: l10n.loadingWindows);
    }
    if (c.windows.isEmpty) {
      return Padding(
        padding: const .all(12),
        child: Text(
          c.query.trim().isEmpty ? l10n.noOpenWindows : l10n.noMatchingWindows,
        ),
      );
    }
    final style = Theme.of(context).textTheme.bodySmall;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        LauncherSectionHeader(
          l10n.openWindowsHeading,
          height: 28,
          trailing: Text(l10n.hyprlandRecentFirst, style: style),
        ),
        Flexible(
          child: SizedBox(
            height: math.min(c.windows.length, 8) * WindowsController.rowExtent,
            child: ListView.builder(
              controller: c.scroll,
              padding: .zero,
              itemExtent: WindowsController.rowExtent,
              itemCount: c.windows.length,
              itemBuilder: (context, index) => _WindowRow(c, index),
            ),
          ),
        ),
      ],
    );
  }
}

class _WindowRow extends StatelessWidget {
  const _WindowRow(this.controller, this.index);

  final WindowsController controller;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final window = c.windows[index];
    final colors = Theme.of(context).colorScheme;
    final selected = window.id == c.selectedId;
    final name = window.appName ?? window.windowClass;
    final error = selected ? c.actionError : null;
    return Padding(
      padding: const .only(bottom: 2),
      child: LauncherResultRow(
        title: launcherHighlight(
          window.title.isEmpty ? name : window.title,
          c.query.trim(),
          colors.primary,
        ),
        subtitle: [
          name,
          if (window.appName != null && window.windowClass.isNotEmpty)
            window.windowClass,
        ].join(' · '),
        subtitleSpan: error == null
            ? null
            : TextSpan(
                text: error,
                style: TextStyle(color: colors.error),
              ),
        leading: Center(child: AppsIcon(icon: window.icon)),
        trailing: Row(
          mainAxisSize: .min,
          spacing: 8,
          children: [
            if (c.showIndices && index < 9) RemyaKeycap('${index + 1}'),
            Text(
              l10n.workspaceNamed(id: window.workspace),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (selected) const RemyaKeycap('↵'),
          ],
        ),
        selected: selected,
        onPressed: c.busy
            ? null
            : () {
                c.select(window);
                unawaited(c.run(window));
              },
      ),
    );
  }
}

LauncherFooter windowsFooter(WindowsController c, {required bool singleLine}) {
  final moveHere = c.currentShortcuts.keycapsOf(.windowsMoveHere);
  return LauncherFooter(
    singleLine: singleLine,
    leading: [
      if (c.selected != null) ...[
        RemyaKeyHint(const ['↵'], label: l10n.focus),
        if (moveHere.isNotEmpty) RemyaKeyHint(moveHere, label: l10n.moveHere),
      ],
      RemyaKeyHint(const ['Esc'], label: l10n.back),
    ],
    trailing: [
      if (c.windows.length > 1) ...[
        RemyaKeyHint(const ['↑', '↓'], label: l10n.navigate),
        RemyaKeyHint(const ['Alt', '1–9'], label: l10n.focusRow),
      ],
    ],
  );
}
