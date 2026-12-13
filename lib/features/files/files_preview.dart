import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:remya_file_icons/remya_file_icons.dart';
import 'package:remya_ui/preview_ui.dart';

import '../launcher/launcher_controls.dart';
import 'files_models.dart';

class FilesPreview extends StatelessWidget {
  const FilesPreview({
    required this.choice,
    required this.result,
    this.data,
    this.loading = false,
    this.compact = false,
    super.key,
  });

  final FileChoice? choice;
  final FilesSearchResult? result;
  final Map<String, dynamic>? data;
  final bool loading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final choice = this.choice;
    if (choice case FileChoice(isCreate: false, entry: final entry?)) {
      return RemyaFilePreview(
        name: entry.name,
        path: entry.path,
        displayPath: entry.displayPath,
        isDirectory: entry.isDirectory,
        isPlace: entry.isPlace,
        isSymlink: entry.kind == 'symlink',
        executable: entry.executable,
        size: entry.size,
        modified: entry.modified,
        snippet: entry.snippet,
        line: entry.line,
        data: data,
        loading: loading,
        compact: compact,
        iconBuilder: FileIconTile.new,
      );
    }
    final body = switch (choice) {
      null => _EmptyPreview(diagnostic: result?.diagnostic),
      FileChoice(kind: .createFile || .createDirectory) => _CreatePreview(
        choice: choice,
        result: result,
        compact: compact,
      ),
      final other => _ActionChoicePreview(choice: other),
    };
    return RemyaPreviewFrame(
      compact: compact,
      child: choice?.isCreate == true
          ? SingleChildScrollView(primary: false, child: body)
          : Center(child: SingleChildScrollView(primary: false, child: body)),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview({this.diagnostic});

  final String? diagnostic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final message =
        _nonEmptyString(diagnostic) ?? 'Select a file or folder to preview';
    return Padding(
      padding: const .symmetric(horizontal: 8, vertical: 16),
      child: Column(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          LauncherIcon(.description, size: 28, color: colors.onSurfaceVariant),
          Text(message, textAlign: .center, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ActionChoicePreview extends StatelessWidget {
  const _ActionChoicePreview({required this.choice});

  final FileChoice choice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final icon = switch (choice.kind) {
      .contents => LauncherIconName.search,
      .filter => LauncherIconName.tune,
      .more => LauncherIconName.more,
      _ => LauncherIconName.description,
    };
    return Padding(
      padding: const .symmetric(horizontal: 8, vertical: 16),
      child: Column(
        mainAxisSize: .min,
        spacing: 6,
        children: [
          LauncherIcon(icon, size: 28, color: colors.onSurfaceVariant),
          if (choice.label.isNotEmpty)
            Text(
              choice.label,
              textAlign: .center,
              maxLines: 2,
              overflow: .ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: .w500),
            ),
          if (choice.detail.isNotEmpty)
            Text(
              choice.detail,
              textAlign: .center,
              maxLines: 3,
              overflow: .ellipsis,
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _CreatePreview extends StatelessWidget {
  const _CreatePreview({
    required this.choice,
    required this.result,
    required this.compact,
  });

  final FileChoice choice;
  final FilesSearchResult? result;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = compact ? 8.0 : 12.0;
    final isDirectory = choice.kind == .createDirectory;
    final name = _nonEmptyString(result?.createName) ?? _fallbackCreateName();
    final createPath =
        _nonEmptyString(result?.createPath) ?? _nonEmptyString(choice.detail);
    final ancestors = result?.createAncestors ?? const <String>[];
    final writable = result?.createWritable ?? true;
    final baseFolder =
        _nonEmptyString(result?.directory) ??
        _inferExistingBase(createPath, result?.createRelative);
    final displayName = isDirectory && !name.endsWith('/') ? '$name/' : name;

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: spacing,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FileIconTile(
            basename: name,
            isDirectory: isDirectory,
            size: 56,
          ),
        ),
        RemyaPreviewTitle(
          title: displayName,
          subtitle: isDirectory ? 'New folder' : 'New file',
        ),
        RemyaPreviewContent(
          child: _CreateTree(
            baseFolder: baseFolder,
            ancestors: ancestors,
            targetName: displayName,
            isDirectory: isDirectory,
          ),
        ),
        if (!writable)
          Container(
            padding: const .symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: .circular(12),
            ),
            child: Row(
              crossAxisAlignment: .start,
              spacing: 8,
              children: [
                Padding(
                  padding: const .only(top: 1),
                  child: LauncherIcon(
                    .warning,
                    size: 16,
                    color: colors.onErrorContainer,
                  ),
                ),
                Expanded(
                  child: Text(
                    'Destination folder is not writable.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (createPath != null) ...[
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          RemyaPreviewPath(createPath),
        ],
      ],
    );
  }

  String _fallbackCreateName() {
    final label = choice.label.trim();
    const folderPrefix = 'Create folder ';
    const filePrefix = 'Create ';
    final stripped = label.startsWith(folderPrefix)
        ? label.substring(folderPrefix.length)
        : label.startsWith(filePrefix)
        ? label.substring(filePrefix.length)
        : label;
    final clean = stripped.endsWith('/')
        ? stripped.substring(0, stripped.length - 1)
        : stripped;
    return clean.isEmpty ? 'Untitled' : clean;
  }

  String? _inferExistingBase(String? fullPath, String? relative) {
    if (fullPath == null || relative == null || relative.isEmpty) return null;
    if (!fullPath.endsWith(relative)) return null;
    final cut = fullPath.length - relative.length;
    if (cut <= 0) return null;
    final prefix = fullPath.substring(0, cut);
    if (prefix.length > 1 && prefix.endsWith('/')) {
      return prefix.substring(0, prefix.length - 1);
    }
    return prefix;
  }
}

class _CreateTree extends StatelessWidget {
  const _CreateTree({
    required this.baseFolder,
    required this.ancestors,
    required this.targetName,
    required this.isDirectory,
  });

  final String? baseFolder;
  final List<String> ancestors;
  final String targetName;
  final bool isDirectory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final rows = <Widget>[];
    var depth = 0;

    if (baseFolder != null) {
      rows.add(
        _TreeRow(
          depth: depth,
          icon: .folder,
          label: condenseFilePath(baseFolder!),
          color: colors.onSurfaceVariant,
        ),
      );
      depth++;
    }

    for (final ancestor in ancestors) {
      rows.add(
        _TreeRow(
          depth: depth,
          icon: .folder,
          label: ancestor.endsWith('/') ? ancestor : '$ancestor/',
          color: colors.onSurfaceVariant,
        ),
      );
      depth++;
    }

    rows.add(
      _TreeRow(
        depth: depth,
        icon: isDirectory ? .folder : .description,
        label: targetName,
        color: colors.primary,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurface,
          fontWeight: .w600,
        ),
      ),
    );

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 4,
      children: rows,
    );
  }
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.depth,
    required this.icon,
    required this.label,
    required this.color,
    this.style,
  });

  final int depth;
  final LauncherIconName icon;
  final String label;
  final Color color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: .only(left: math.min(depth, 4) * 12.0),
      child: Row(
        spacing: 6,
        children: [
          LauncherIcon(icon, size: 14, color: color),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: .ellipsis,
              style: style ?? theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

String? _nonEmptyString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;
