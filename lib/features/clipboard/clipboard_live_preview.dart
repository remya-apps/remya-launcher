import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:remya_file_icons/remya_file_icons.dart';
import 'package:remya_ui/preview_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';
import 'clipboard_client.dart';
import 'clipboard_color.dart';
import 'clipboard_preview.dart';

String clipboardRelativeTime(DateTime timestamp) {
  final age = DateTime.now().difference(timestamp);
  if (age.inMinutes < 1) return l10n.justNow;
  if (age.inHours < 1) return l10n.shortMinutes(count: age.inMinutes);
  if (age.inDays < 1) return l10n.shortHours(count: age.inHours);
  return l10n.shortDays(count: age.inDays);
}

class ClipboardLivePreview extends StatelessWidget {
  const ClipboardLivePreview({
    required this.entry,
    required this.detail,
    required this.hints,
    required this.revealed,
    required this.compact,
    this.onColor,
    super.key,
  });

  final ClipboardEntry entry;
  final ClipboardDetail? detail;
  final List<RemyaKeyHint> hints;
  final String? revealed;
  final bool compact;
  final ValueChanged<String>? onColor;

  @override
  Widget build(BuildContext context) {
    final locale = MaterialLocalizations.of(context);
    final copied = entry.copiedAt.toLocal();
    final detail = this.detail;
    final dimensions = detail?.width != null && detail?.height != null
        ? '${detail!.width} × ${detail.height}'
        : null;
    final summary = entry.kind == .image && dimensions != null
        ? '$dimensions · ${entry.mimeTypes.firstOrNull?.split('/').last.toUpperCase() ?? l10n.image}'
        : entry.summary;
    return ClipboardPreview(
      type: entry.kind.label,
      compact: compact,
      summary: summary,
      content: _content(context),
      metadata: {
        l10n.copied:
            '${locale.formatShortDate(copied)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(copied))}',
        if (entry.mimeTypes.isNotEmpty && entry.kind != .hidden)
          'MIME': entry.mimeTypes.join(', '),
        if (entry.timesCopied > 1) l10n.timesCopied: '${entry.timesCopied}',
        if (detail?.size case final size?)
          l10n.size: size < 1024
              ? '$size B'
              : size < 1024 * 1024
              ? '${(size / 1024).toStringAsFixed(1)} KB'
              : '${(size / (1024 * 1024)).toStringAsFixed(1)} MB',
        if (entry.kind == .hidden) l10n.storedOnDisk: l10n.no,
      },
      hints: hints,
    );
  }

  Widget _content(BuildContext context) {
    final detail = this.detail;
    if (entry.kind == .hidden) {
      return RemyaPreviewContent(
        child: _HiddenPreview(
          key: ValueKey(entry.id),
          expiry: entry.expiresAt,
          revealed: revealed,
        ),
      );
    }
    if (detail == null) {
      return LinearProgressIndicator(semanticsLabel: l10n.loadingPreview);
    }
    final text = detail.text ?? '';
    final color = clipboardColor(entry.color);
    return switch (entry.kind) {
      .text => RemyaPreviewContent(child: _TextLines(text)),
      .command => RemyaPreviewCode(
        text,
        language: 'shell',
        lineNumbers: false,
        wrap: true,
      ),
      .code => RemyaPreviewCode(text),
      // Plain Text: the code theme's card and text color, no token colors.
      .link => RemyaPreviewCode(
        text,
        language: 'txt',
        lineNumbers: false,
        wrap: true,
      ),
      .image => _ImagePreview(detail, thumbnailOnly: entry.thumbnailOnly),
      .color when color != null => _ColorPreview(
        color,
        formats: clipboardColorFormats(entry.color!, color),
        onFormat: onColor,
      ),
      .color => RemyaPreviewContent(child: _TextLines(text, mono: true)),
      .files => _filesPreview(detail),
      .hidden => const SizedBox.shrink(),
    };
  }

  Widget _filesPreview(ClipboardDetail detail) {
    final fallback = RemyaPreviewContent(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          for (final path in detail.files.take(24)) _FileLine(path),
          if (detail.files.length > 24)
            Text(l10n.moreFiles(count: detail.files.length - 24)),
        ],
      ),
    );
    if (detail.files.length == 1 && isSvgFilePath(detail.files.first)) {
      return RemyaSvgFile(
        path: detail.files.first,
        fit: .contain,
        semanticLabel: l10n.clipboardImage,
        fallback: fallback,
        wrapper: (context, child) => RemyaPreviewImageFrame(child: child),
      );
    }
    return fallback;
  }
}

class _TextLines extends StatelessWidget {
  const _TextLines(this.text, {this.mono = false});

  final String text;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 6,
      children: [
        Text(
          lines.take(8).join('\n'),
          style: mono
              ? remyaPreviewMono(context)
              : const TextStyle(fontSize: 13, height: 1.5),
        ),
        if (lines.length > 8) Text(l10n.moreLines(count: lines.length - 8)),
      ],
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview(this.detail, {required this.thumbnailOnly});

  final ClipboardDetail detail;
  final bool thumbnailOnly;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 8,
    children: [
      if (detail.thumbnail case final thumbnail?)
        RemyaPreviewImageFrame(
          child: Image.memory(
            thumbnail,
            fit: .contain,
            semanticLabel: l10n.clipboardImage,
            errorBuilder: (context, error, stack) =>
                Text(l10n.imagePreviewUnavailable),
          ),
        )
      else
        Text(l10n.imagePreviewUnavailable),
      if (thumbnailOnly) Text(l10n.thumbnailOnlyOriginalImageUnavailable),
    ],
  );
}

class _ColorPreview extends StatelessWidget {
  const _ColorPreview(this.color, {required this.formats, this.onFormat});

  final Color color;
  final List<String> formats;
  final ValueChanged<String>? onFormat;

  static const _names = ['HEX', 'RGB', 'HSL', 'OKLCH'];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    spacing: 12,
    children: [
      Container(
        height: 72,
        decoration: BoxDecoration(color: color, borderRadius: .circular(12)),
      ),
      RemyaPreviewContent(
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            for (final (index, value) in formats.indexed)
              InkWell(
                onTap: onFormat == null ? null : () => onFormat!(value),
                child: Padding(
                  padding: const .symmetric(vertical: 4),
                  child: Row(
                    spacing: 6,
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(
                          _names[index],
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      Expanded(
                        child: Text(value, style: remyaPreviewMono(context)),
                      ),
                      RemyaKeycap('${index + 1}'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _FileLine extends StatefulWidget {
  const _FileLine(this.path);

  final String path;

  @override
  State<_FileLine> createState() => _FileLineState();
}

class _FileLineState extends State<_FileLine> {
  late final _type = FileSystemEntity.type(widget.path);

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final segments = path.split('/');
    final title = segments.last.isEmpty ? path : segments.last;
    final parent = segments.length > 1
        ? segments.take(segments.length - 1).join('/')
        : '';
    return FutureBuilder<FileSystemEntityType>(
      future: _type,
      builder: (context, snapshot) {
        final missing = snapshot.data == FileSystemEntityType.notFound;
        return Opacity(
          opacity: missing ? .55 : 1,
          child: Row(
            spacing: 8,
            children: [
              FileIconTile(
                basename: title,
                isDirectory: snapshot.data == FileSystemEntityType.directory,
                size: 28,
                iconSize: 18,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(title, maxLines: 1, overflow: .ellipsis),
                    if (parent.isNotEmpty || missing)
                      Text(
                        missing ? l10n.noLongerExists(path: parent) : parent,
                        maxLines: 2,
                        overflow: .ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HiddenPreview extends StatefulWidget {
  const _HiddenPreview({
    required this.expiry,
    required this.revealed,
    super.key,
  });

  final DateTime? expiry;
  final String? revealed;

  @override
  State<_HiddenPreview> createState() => _HiddenPreviewState();
}

class _HiddenPreviewState extends State<_HiddenPreview> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    if (widget.expiry != null) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_remaining() == 0) _clock?.cancel();
        setState(() {});
      });
    }
  }

  int _remaining() =>
      ((widget.expiry?.difference(DateTime.now()).inMilliseconds ?? 0) / 1000)
          .ceil()
          .clamp(0, 45);

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remaining();
    return Column(
      spacing: 8,
      children: [
        const LauncherIcon(.lock, size: 28),
        Text(
          remaining > 0 ? widget.revealed ?? '••••••••••••' : l10n.expired,
          maxLines: 8,
          overflow: .ellipsis,
          textAlign: .center,
          style: const TextStyle(fontSize: 16),
        ),
        if (remaining > 0)
          Text(
            l10n.holdToReveal(
              keys: 'Ctrl + Space',
              time: '0:${remaining.toString().padLeft(2, '0')}',
            ),
          ),
        if (widget.expiry != null)
          LinearProgressIndicator(
            value: remaining / 45,
            borderRadius: .circular(3),
            semanticsLabel: l10n.timeRemaining,
          ),
      ],
    );
  }
}
