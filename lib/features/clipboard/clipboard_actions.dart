import 'package:flutter/services.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/markdown_link.dart';
import 'clipboard_client.dart';
import 'clipboard_color.dart';
import 'clipboard_platform.dart';

final _hiddenCommandCharacter = RegExp(
  r'(?! )[\p{C}\p{Default_Ignorable_Code_Point}\p{White_Space}\u2800]',
  unicode: true,
);

class ClipboardActions {
  const ClipboardActions({
    required this.client,
    required this.platform,
    required this.onPasted,
    required this.onCopied,
    required this.onChanged,
    required this.editText,
    required this.commandPreview,
    required this.confirmCommand,
  });

  final ClipboardClient client;
  final ClipboardPlatform platform;
  final Future<void> Function() onPasted;
  final void Function() onCopied;
  final Future<void> Function() onChanged;
  final Future<String?> Function(String) editText;
  final String? Function(ClipboardEntry) commandPreview;
  final Future<bool> Function(String, {required bool escaped}) confirmCommand;

  Future<void> paste(ClipboardEntry entry, {String mode = 'original'}) async {
    await client.publish(entry.id, mode: mode);
    await onPasted();
  }

  Future<void> pasteText(String text) async {
    await client.publishText(text);
    await onPasted();
  }

  Future<void> _copy(ClipboardEntry entry) async {
    await client.publish(entry.id);
    onCopied();
  }

  Future<void> _delete(ClipboardEntry entry) async {
    await client.delete(entry.id);
    await onChanged();
  }

  Future<void> _pin(ClipboardEntry entry) async {
    await client.setPinned(entry.id, !entry.pinned);
    await onChanged();
  }

  Future<void> _edit(ClipboardEntry entry) async {
    final edited = await editText(await client.text(entry.id));
    if (edited != null) await pasteText(edited);
  }

  Future<void> _openCode(ClipboardEntry entry) async {
    final (text, detail) = await (
      client.text(entry.id),
      client.detail(entry.id),
    ).wait;
    if (await platform.openCodeInEditor(text, detail.language)) {
      await platform.close();
    }
  }

  Future<void> _runCommand(ClipboardEntry entry) async {
    // Tie the shortcut to the preview visible when the user chose Run.
    final preview = commandPreview(entry);
    final command = await client.text(entry.id);
    if (command.contains('\x00')) {
      throw ClipboardServiceException(
        l10n.aCommandContainingANullCharacterCannot,
      );
    }
    final escaped = _hiddenCommandCharacter.hasMatch(command);
    if (escaped || command != preview || command != commandPreview(entry)) {
      final reviewed = escaped
          ? command
                .replaceAll(r'\', r'\\')
                .replaceAllMapped(
                  _hiddenCommandCharacter,
                  (match) => switch (match[0]!) {
                    '\n' => '\\n\n',
                    '\r' => r'\r',
                    '\t' => r'\t',
                    final character =>
                      '\\u{${character.runes.single.toRadixString(16)}}',
                  },
                )
          : command;
      if (!await confirmCommand(reviewed, escaped: escaped)) return;
    }
    await platform.runInTerminal(command);
    await platform.close();
  }

  Future<void> _openLink(ClipboardEntry entry) async {
    await platform.openLink((await client.text(entry.id)).trim());
    await platform.close();
  }

  Future<void> _pasteMarkdown(ClipboardEntry entry) async {
    final text = (await client.text(entry.id)).trim();
    final uri = Uri.parse(text);
    await pasteText(markdownLink(uri.host, text));
  }

  Future<void> _imageAction(ClipboardEntry entry, {required bool save}) async {
    final image = await client.image(entry.id);
    if (save) {
      await platform.saveImage(image.mime, image.bytes);
    } else if (await platform.openImageInEditor(image.mime, image.bytes)) {
      await platform.close();
    }
  }

  List<ClipboardAction> forEntry(ClipboardEntry entry) {
    final color = clipboardColor(entry.color);
    final formats = color == null
        ? const <String>[]
        : clipboardColorFormats(entry.color!, color);
    return [
      if (entry.canPaste)
        ClipboardAction(LogicalKeyboardKey.enter, '↵', switch (entry.kind) {
          .text when entry.mimeTypes.contains('text/html') =>
            l10n.pasteKeepsFormatting,
          .image => l10n.pasteImage,
          .link => l10n.pasteUrl,
          .files => l10n.pasteFiles,
          .color => l10n.pasteAsCopied,
          _ => l10n.paste,
        }, () => paste(entry)),
      ...switch (entry.kind) {
        .text => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.pasteAsPlainText,
            () => paste(entry, mode: 'plain'),
            ctrl: true,
          ),
        ],
        .command => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.runInTerminal,
            () => _runCommand(entry),
            ctrl: true,
          ),
        ],
        .code => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.openInEditor,
            () => _openCode(entry),
            ctrl: true,
          ),
        ],
        .image when entry.canPaste => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.saveAs,
            () => _imageAction(entry, save: true),
            ctrl: true,
          ),
          ClipboardAction(
            LogicalKeyboardKey.keyE,
            'E',
            l10n.openInEditor,
            () => _imageAction(entry, save: false),
            ctrl: true,
          ),
        ],
        .link => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.openInBrowser,
            () => _openLink(entry),
            ctrl: true,
          ),
          ClipboardAction(
            LogicalKeyboardKey.keyE,
            'E',
            l10n.pasteAsMarkdownLink,
            () => _pasteMarkdown(entry),
            ctrl: true,
          ),
        ],
        .files => [
          ClipboardAction(
            LogicalKeyboardKey.enter,
            '↵',
            l10n.pastePathsAsText,
            () => paste(entry, mode: 'paths'),
            ctrl: true,
          ),
          ClipboardAction(
            LogicalKeyboardKey.keyO,
            'O',
            l10n.revealInFileManager,
            () async {
              await platform.revealFiles((await client.detail(entry.id)).files);
              await platform.close();
            },
            ctrl: true,
          ),
        ],
        _ => const <ClipboardAction>[],
      },
      if (const {
        ClipboardKind.text,
        ClipboardKind.command,
        ClipboardKind.code,
      }.contains(entry.kind))
        ClipboardAction(
          LogicalKeyboardKey.keyE,
          'E',
          l10n.editBeforePasting,
          () => _edit(entry),
          ctrl: true,
        ),
      for (final (index, format) in formats.indexed)
        ClipboardAction(
          const [
            LogicalKeyboardKey.digit1,
            LogicalKeyboardKey.digit2,
            LogicalKeyboardKey.digit3,
            LogicalKeyboardKey.digit4,
          ][index],
          '${index + 1}',
          l10n.pasteInThatFormat,
          () => pasteText(format),
          alt: true,
        ),
      if (entry.canPaste)
        ClipboardAction(
          LogicalKeyboardKey.keyC,
          'C',
          l10n.copyOnly,
          () => _copy(entry),
          ctrl: true,
        ),
      if (entry.kind != .hidden)
        ClipboardAction(
          LogicalKeyboardKey.keyD,
          'D',
          entry.pinned ? l10n.unpin : l10n.pin,
          () => _pin(entry),
          ctrl: true,
        ),
      ClipboardAction(
        LogicalKeyboardKey.delete,
        'Del',
        entry.kind == .hidden ? l10n.clearNow : l10n.delete,
        () => _delete(entry),
        shift: true,
      ),
    ];
  }
}

class ClipboardAction {
  const ClipboardAction(
    this.key,
    this.keyLabel,
    this.label,
    this.run, {
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  final LogicalKeyboardKey key;
  final String keyLabel;
  final String label;
  final Future<void> Function() run;
  final bool ctrl;
  final bool shift;
  final bool alt;

  RemyaKeyHint get hint => RemyaKeyHint([
    if (ctrl) 'Ctrl',
    if (shift) '⇧',
    if (alt) 'Alt',
    keyLabel,
  ], label: label);
}
