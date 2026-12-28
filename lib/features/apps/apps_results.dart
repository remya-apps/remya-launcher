import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';
import '../launcher/launcher_details.dart';
import '../launcher/launcher_panel.dart';
import '../launcher/launcher_results.dart';
import 'apps_client.dart';
import 'apps_icon.dart';
import 'apps_search_controller.dart';

typedef _ResultBlock = (double, Widget Function(), bool);

class AppsResults extends StatefulWidget {
  const AppsResults(
    this.controller, {
    required this.tileColumns,
    required this.onActions,
    this.selectionVisible = true,
    super.key,
  });

  final AppsSearchController controller;
  final int tileColumns;
  final ValueChanged<AppChoice> onActions;
  final bool selectionVisible;

  @override
  State<AppsResults> createState() => _AppsResultsState();
}

class _AppsResultsState extends State<AppsResults> {
  final _inlineSelection = GlobalKey();
  (int, bool)? _lastScroll;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.available) return const SizedBox.shrink();
    if (c.error case final error?) {
      return c.inApps
          ? Padding(
              padding: const .all(12),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(child: Text(error)),
                  TextButton(
                    onPressed: () => c.update(.apps, c.query, immediate: true),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink();
    }
    if (c.loading && c.result.total == 0) {
      return c.inApps
          ? LinearProgressIndicator(semanticsLabel: l10n.loadingApps)
          : const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final blocks = <_ResultBlock>[];
    void add(double height, Widget Function() build, {bool selected = false}) =>
        blocks.add((height, build, selected));
    void header(String name, {String? meta, bool child = false}) => add(
      28,
      () => AppIndent(
        enabled: child,
        child: LauncherSectionHeader(
          name,
          height: 28,
          trailing: meta == null ? null : _Meta(meta, small: true),
        ),
      ),
    );
    void row(AppChoice choice, {bool child = false}) => add(
      58,
      () => AppIndent(
        enabled: child,
        child: Padding(
          padding: const .only(bottom: 2),
          child: AppResultRow(
            c,
            choice,
            selected: widget.selectionVisible && c.isSelected(choice),
            indexLabel: switch (c.showIndices
                ? c.quickChoices.indexWhere((r) => r.id == choice.id)
                : -1) {
              -1 => null,
              final index => '${index + 1}',
            },
            onSecondaryTap: choice.isParent && !c.busy
                ? () => widget.onActions(choice)
                : null,
            onPressed: c.busy
                ? null
                : () {
                    c.select(choice);
                    unawaited(c.run(choice));
                  },
          ),
        ),
      ),
      selected: widget.selectionVisible && c.isSelected(choice),
    );

    final tiles = c.tiles;
    if (tiles.isNotEmpty) {
      add(
        28,
        () => LauncherSectionHeader(
          c.inApps ? l10n.frequentHeading : l10n.pinnedHeading,
          height: 28,
          trailing: Row(
            spacing: 4,
            children: [
              const _Meta('Alt +', small: true),
              const RemyaKeycap('1'),
              if (tiles.length > 1) ...[
                const _Meta('…', small: true),
                RemyaKeycap('${tiles.length.clamp(1, 9)}'),
              ],
            ],
          ),
        ),
      );
      final columns = widget.tileColumns;
      for (var start = 0; start < tiles.length; start += columns) {
        final offset = start;
        final end = math.min(start + columns, tiles.length);
        add(
          96,
          () => Padding(
            padding: const .fromLTRB(4, 4, 4, 4),
            child: Row(
              spacing: 8,
              children: [
                for (var i = offset; i < offset + columns; i++)
                  Expanded(
                    child: i < end
                        ? _PinnedApp(c, tiles[i], i + 1, widget.onActions)
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
          selected: tiles
              .sublist(offset, end)
              .any((app) => c.isSelected(AppChoice(app, frequent: true))),
        );
      }
    }
    if (c.apps.isNotEmpty) {
      header(
        c.result.hidden
            ? l10n.hiddenHeading
            : c.empty
            ? l10n.allAppsHeading
            : l10n.appsHeading,
        meta: !c.inApps
            ? null
            : c.result.hidden
            ? l10n.ctrlHToShow
            : c.expandedId != null
            ? l10n.countOfTotal(count: c.result.matched, total: c.result.total)
            : c.empty
            ? l10n.countByName(count: c.result.total)
            : l10n.nameKindKeywords,
      );
      for (final app in c.apps) {
        row(AppChoice(app));
        if (c.expandedId != app.id || app.actionId != null) continue;
        if (app.windows.isNotEmpty) {
          header(l10n.openWindowsHeading, meta: 'Hyprland', child: true);
          for (final window in app.windows) {
            row(AppChoice(app, window: window), child: true);
          }
        }
        if (app.actions.isNotEmpty) {
          header(l10n.desktopActionsHeading, meta: app.id, child: true);
          for (final action in app.actions) {
            row(AppChoice(app, action: action), child: true);
          }
        }
      }
    }
    if (c.elsewhere && c.ready) {
      add(
        46,
        () => Container(
          padding: const .symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: .circular(20),
          ),
          child: Row(
            spacing: 12,
            children: [
              const LauncherIcon(.apps, size: 18),
              Expanded(child: Text(l10n.noAppMatches(query: c.query.trim()))),
              if (widget.tileColumns == 6)
                _Meta(l10n.checkedNamesKindsKeywordsAndHiddenApps),
            ],
          ),
        ),
      );
      if (c.result.packages.isNotEmpty) {
        header(l10n.installHeading, meta: l10n.localPackageDatabasesOffline);
        for (final package in c.result.packages) {
          row(AppChoice.install(package));
        }
      }
      add(
        28,
        () => LauncherSectionHeader(
          l10n.elsewhereHeading,
          height: 28,
          trailing: const RemyaKeyHint(['Ctrl', '↵']),
        ),
      );
      row(const AppChoice.web());
    }
    if (blocks.isEmpty) {
      if (!c.inApps) return const SizedBox.shrink();
      add(
        44,
        () => Padding(
          padding: const .all(12),
          child: Text(
            c.empty ? l10n.noVisibleApplications : l10n.noMatchingApps,
          ),
        ),
      );
    }

    final scroll = (c.selectionRevision, widget.selectionVisible);
    if (scroll != _lastScroll) {
      _lastScroll = scroll;
      var start = 0.0;
      for (final (height, _, selected) in blocks) {
        if (selected) {
          final target = start;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _lastScroll != scroll) return;
            if (!c.inApps) {
              if (_inlineSelection.currentContext case final context?) {
                Scrollable.ensureVisible(
                  context,
                  alignmentPolicy: .keepVisibleAtStart,
                );
                Scrollable.ensureVisible(
                  context,
                  alignmentPolicy: .keepVisibleAtEnd,
                );
              }
              return;
            }
            if (!c.scroll.hasClients) return;
            final position = c.scroll.position;
            final end = target + height;
            final visibleTop = position.pixels;
            final visibleBottom = position.pixels + position.viewportDimension;
            if (target < visibleTop || end > visibleBottom) {
              final next = target < visibleTop
                  ? target
                  : end - position.viewportDimension;
              c.scroll.jumpTo(next.clamp(0.0, position.maxScrollExtent));
            }
          });
          break;
        }
        start += height;
      }
    }

    if (!c.inApps) {
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final (height, build, selected) in blocks)
            SizedBox(
              key: selected ? _inlineSelection : null,
              height: height,
              child: build(),
            ),
        ],
      );
    }
    final height = blocks.fold(0.0, (sum, block) => sum + block.$1);
    return SizedBox(
      height: math.max(height, c.menuApp == null ? 0 : 408),
      child: ListView.builder(
        controller: c.scroll,
        padding: .zero,
        itemCount: blocks.length,
        itemExtentBuilder: (index, _) => blocks[index].$1,
        itemBuilder: (_, index) => blocks[index].$2(),
      ),
    );
  }
}

class _PinnedApp extends StatelessWidget {
  const _PinnedApp(this.controller, this.app, this.index, this.onActions);

  final AppsSearchController controller;
  final LauncherAppEntry app;
  final int index;
  final ValueChanged<AppChoice> onActions;

  @override
  Widget build(BuildContext context) {
    final choice = AppChoice(app, frequent: true);
    return LauncherPinnedTile(
      label: app.name,
      icon: AppsIcon.app(app, size: 36),
      shortcut: index <= 9 ? '$index' : '',
      selected: controller.isSelected(choice),
      onSecondaryTap: controller.busy ? null : () => onActions(choice),
      onPressed: () {
        controller.select(choice);
        unawaited(controller.run(choice));
      },
    );
  }
}

class AppIndent extends StatelessWidget {
  const AppIndent({required this.enabled, required this.child, super.key});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => !enabled
      ? child
      : Padding(
          padding: const .only(left: 27),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  width: 2,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: Padding(padding: const .only(left: 14), child: child),
          ),
        );
}

class AppResultRow extends StatelessWidget {
  const AppResultRow(
    this.controller,
    this.choice, {
    required this.selected,
    this.indexLabel,
    this.onPressed,
    this.onSecondaryTap,
    super.key,
  });

  final AppsSearchController controller;
  final AppChoice choice;
  final bool selected;
  final String? indexLabel;
  final VoidCallback? onPressed;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = Theme.of(context).colorScheme;
    final app = choice.app;
    final package = choice.package;
    final window = choice.window;
    final action = choice.action;
    final error = c.errorFor(choice);
    final query = c.query.trim();
    var title = '';
    var description = '';
    var meta = '';
    var primary = l10n.open;
    var match = query;
    var icon = LauncherIconName.apps;
    InlineSpan? subtitle;
    if (window != null) {
      title = window.title.isEmpty ? app!.name : window.title;
      description = l10n.workspaceNamed(id: window.workspace);
      meta = l10n.workspaceShort(id: window.workspace);
      primary = l10n.focus;
      icon = .window;
      match = '';
    } else if (action != null) {
      title = action.name;
      description = l10n.actionNamed(id: action.id);
      primary = l10n.run;
      icon = action.id.contains('private') || action.id.contains('incognito')
          ? .lock
          : .openNew;
      match = '';
    } else if (app != null) {
      final running = app.windows.isNotEmpty;
      final directAction = app.actions
          .where((a) => a.id == app.actionId)
          .firstOrNull;
      title = directAction == null
          ? app.name
          : '${app.name} › ${directAction.name}';
      description = app.description;
      if (app.matchKind == 'kind') {
        final kind = app.matchText ?? app.description;
        final (before, after) = messageParts(
          (value) => l10n.matchedKind(kind: value),
        );
        subtitle = TextSpan(
          text: before,
          children: [
            launcherHighlight(kind, query, colors.primary),
            TextSpan(text: after),
          ],
        );
      } else if (app.matchKind == 'keyword' || app.matchKind == 'comment') {
        final matchText = app.matchText ?? '';
        final (before, after) = messageParts(
          app.matchKind == 'keyword'
              ? (value) => l10n.matchedKeyword(text: value)
              : (value) => l10n.matchedComment(text: value),
        );
        subtitle = TextSpan(
          text:
              '${description.isEmpty || description == matchText ? '' : '$description · '}$before',
          children: [
            launcherHighlight(matchText, query, colors.primary),
            TextSpan(text: after),
          ],
        );
      } else {
        final detail = directAction != null
            ? l10n.actionNamed(id: directAction.id)
            : running && selected
            ? l10n.runningOnWorkspace(id: app.windows.first.workspace)
            : running && c.expandedId == app.id
            ? l10n.openWindowCount(count: app.windows.length)
            : app.source == 'Flatpak'
            ? app.id.replaceFirst(RegExp(r'\.desktop$'), '')
            : app.terminal
            ? l10n.opensInTerminal
            : '';
        description = [
          description,
          detail,
        ].where((s) => s.isNotEmpty).join(' · ');
      }
      primary = directAction != null ? l10n.run : l10n.open;
      meta = c.expandedId == app.id && directAction == null
          ? l10n.expanded
          : running
          ? l10n.runningCount(count: app.windows.length)
          : app.source ?? (app.terminal ? l10n.terminalApp : '');
    } else if (package != null) {
      title = package.name;
      description = package.description;
      meta = package.source;
      primary = l10n.install;
      icon = .download;
    } else {
      title = l10n.searchTheWebFor(query: query);
      description = 'DuckDuckGo';
      icon = .search;
    }

    final trailing = <Widget>[
      if (indexLabel case final label?) RemyaKeycap(label),
      if (selected) _Meta(primary),
      if (selected) const RemyaKeycap('↵'),
      if (!selected && meta.isNotEmpty) _Meta(meta),
    ];
    return Opacity(
      opacity: app?.hidden == true && !selected ? .68 : 1,
      child: LauncherResultRow(
        title: launcherHighlight(title, match, colors.primary),
        subtitle: description,
        subtitleSpan: error == null
            ? subtitle
            : TextSpan(
                text: error,
                style: TextStyle(color: colors.error),
              ),
        leading: choice.isParent || app?.actionId != null
            ? Center(child: AppsIcon.app(app!))
            : LauncherCommandTile.symbol(icon),
        trailing: trailing.isEmpty
            ? null
            : Row(mainAxisSize: .min, spacing: 8, children: trailing),
        selected: selected,
        onPressed: onPressed,
        onSecondaryTap: onSecondaryTap,
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.text, {this.small = false});
  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: .ellipsis,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontSize: small ? 11 : 12),
  );
}

class AppsActionsMenu extends StatelessWidget {
  const AppsActionsMenu(this.controller, {super.key});

  final AppsSearchController controller;

  @override
  Widget build(BuildContext context) {
    final app = controller.menuApp!;
    final textStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 13, fontWeight: .w600);
    return LauncherActionsMenu(
      title: app.name,
      filter: TextField(
        controller: controller.menuFilter,
        focusNode: controller.menuFocus,
        showCursor: controller.menuFilter.text.isNotEmpty,
        onChanged: (_) => controller.filterMenu(),
        style: textStyle,
        decoration: InputDecoration(
          hintText: app.name,
          hintStyle: textStyle,
          isCollapsed: true,
          border: .none,
        ),
        scrollPadding: .zero,
      ),
      actions: [
        for (final action in controller.menuActions)
          LauncherAction(
            action.label,
            action.icon,
            action.keys,
            destructive: action.danger,
            onPressed: () => unawaited(controller.runMenu(action)),
          ),
      ],
      selectedIndex: controller.menuIndex,
    );
  }
}

class AppsSearchHint extends StatelessWidget {
  const AppsSearchHint(this.controller, {super.key});

  final AppsSearchController controller;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller.expandedId != null) {
      final collapse = controller.currentShortcuts.keycapsOf(.appsCollapse);
      if (collapse.isNotEmpty) {
        return RemyaKeyHint(collapse, label: l10n.collapse);
      }
    }
    return _Meta(
      controller.empty
          ? l10n.appCount(count: controller.result.total)
          : l10n.countOfTotal(
              count: controller.result.matched,
              total: controller.result.total,
            ),
    );
  }
}

LauncherFooter appsFooter(AppsSearchController c, {required bool singleLine}) {
  final s = c.currentShortcuts;
  final selected = c.selected;
  if (c.status case final status?) {
    return LauncherFooter(leading: [RemyaKeyHint(const [], label: status)]);
  }
  if (c.menuApp != null) {
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        RemyaKeyHint(const ['↑', '↓'], label: l10n.choose),
        RemyaKeyHint(const ['↵'], label: l10n.runAction),
        RemyaKeyHint(const ['Esc'], label: l10n.backToResults),
      ],
    );
  }
  if (c.expandedId != null) {
    final collapse = s.keycapsOf(.appsCollapse);
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        RemyaKeyHint(const ['↑', '↓'], label: l10n.choose),
        RemyaKeyHint(const ['↵'], label: l10n.run),
        if (collapse.isNotEmpty) RemyaKeyHint(collapse, label: l10n.collapse2),
      ],
      trailing: [
        RemyaKeyHint(const ['Esc'], label: l10n.back),
      ],
    );
  }
  if (c.elsewhere) {
    final searchWeb = s.keycapsOf(.appsNewWindow);
    final packageInfo = s.keycapsOf(.appsPackageInfo);
    return LauncherFooter(
      singleLine: singleLine,
      leading: [
        if (selected?.package != null)
          RemyaKeyHint(const ['↵'], label: l10n.installInTerminal),
        if (searchWeb.isNotEmpty)
          RemyaKeyHint(searchWeb, label: l10n.searchWeb),
        if (selected?.package != null && packageInfo.isNotEmpty)
          RemyaKeyHint(packageInfo, label: l10n.packageInfo),
      ],
      trailing: [
        RemyaKeyHint(const ['Esc'], label: l10n.clear),
      ],
    );
  }
  final app = selected?.app;
  final newWindow = s.keycapsOf(.appsNewWindow);
  final expand = s.keycapsOf(.appsExpand);
  final showHidden = s.keycapsOf(.appsShowHidden);
  final actions = s.keycapsOf(.openActions);
  return LauncherFooter(
    singleLine: singleLine,
    leading: [
      if (c.empty) RemyaKeyHint(const ['↑', '↓'], label: l10n.navigate),
      if (app != null) ...[
        RemyaKeyHint(const [
          '↵',
        ], label: app.actionId != null ? l10n.run : l10n.open),
        if (newWindow.isNotEmpty)
          RemyaKeyHint(newWindow, label: l10n.newWindow),
        if (!c.empty &&
            (app.windows.isNotEmpty || app.actions.isNotEmpty) &&
            expand.isNotEmpty)
          RemyaKeyHint(expand, label: l10n.expandApp),
        if (app.hidden && showHidden.isNotEmpty)
          RemyaKeyHint(showHidden, label: l10n.showInLauncher),
      ] else
        RemyaKeyHint(const ['Esc'], label: c.empty ? l10n.back : l10n.clear),
    ],
    trailing: [
      if (selected?.isParent == true && actions.isNotEmpty)
        RemyaKeyHint(actions, label: l10n.actions),
    ],
  );
}
