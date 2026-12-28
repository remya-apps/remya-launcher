import 'package:flutter/services.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/markdown_link.dart';
import '../shortcuts/launcher_shortcuts.dart';
import '../shortcuts/shortcut_binding.dart';
import 'clipboard_client.dart';
import 'clipboard_color.dart';
import 'clipboard_platform.dart';

LauncherShortcuts _defaultShortcuts() => const LauncherShortcuts.defaults();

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
    this.shortcuts = _defaultShortcuts,
  });

  final ClipboardClient client;
  final ClipboardPlatform platform;
  final Future<void> Function() onPasted;
  final void Function() onCopied;
  final Future<void> Function() onChanged;
  final Future<String?> Function(String) editText;
  final String? Function(ClipboardEntry) commandPreview;
  final Future<bool> Function(String, {required bool escaped}) confirmCommand;
  final LauncherShortcuts Function() shortcuts;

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
    final s = shortcuts();
    final secondary = s.bindingOf(.clipboardSecondaryAction);
    final edit = s.bindingOf(.clipboardEdit);
    final revealFiles = s.bindingOf(.clipboardRevealFiles);
    final copyOnly = s.bindingOf(.clipboardCopyOnly);
    final pin = s.bindingOf(.clipboardPin);
    final del = s.bindingOf(.clipboardDelete);
    final color = clipboardColor(entry.color);
    final formats = color == null
        ? const <String>[]
        : clipboardColorFormats(entry.color!, color);
    return [
      if (entry.canPaste)
        ClipboardAction(
          const LauncherShortcut(LogicalKeyboardKey.enter),
          switch (entry.kind) {
            .text when entry.mimeTypes.contains('text/html') =>
              l10n.pasteKeepsFormatting,
            .image => l10n.pasteImage,
            .link => l10n.pasteUrl,
            .files => l10n.pasteFiles,
            .color => l10n.pasteAsCopied,
            _ => l10n.paste,
          },
          () => paste(entry),
          inFooter: true,
        ),
      ...switch (entry.kind) {
        .text when secondary != null => [
          ClipboardAction(
            secondary,
            l10n.pasteAsPlainText,
            () => paste(entry, mode: 'plain'),
            inFooter: true,
          ),
        ],
        .command when secondary != null => [
          ClipboardAction(
            secondary,
            l10n.runInTerminal,
            () => _runCommand(entry),
            inFooter: true,
          ),
        ],
        .code when secondary != null => [
          ClipboardAction(
            secondary,
            l10n.openInEditor,
            () => _openCode(entry),
            inFooter: true,
          ),
        ],
        .image when entry.canPaste => [
          if (secondary != null)
            ClipboardAction(
              secondary,
              l10n.saveAs,
              () => _imageAction(entry, save: true),
              inFooter: true,
            ),
          if (edit != null)
            ClipboardAction(
              edit,
              l10n.openInEditor,
              () => _imageAction(entry, save: false),
            ),
        ],
        .link => [
          if (secondary != null)
            ClipboardAction(
              secondary,
              l10n.openInBrowser,
              () => _openLink(entry),
              inFooter: true,
            ),
          if (edit != null)
            ClipboardAction(
              edit,
              l10n.pasteAsMarkdownLink,
              () => _pasteMarkdown(entry),
            ),
        ],
        .files => [
          if (secondary != null)
            ClipboardAction(
              secondary,
              l10n.pastePathsAsText,
              () => paste(entry, mode: 'paths'),
              inFooter: true,
            ),
          if (revealFiles != null)
            ClipboardAction(revealFiles, l10n.revealInFileManager, () async {
              await platform.revealFiles((await client.detail(entry.id)).files);
              await platform.close();
            }),
        ],
        _ => const <ClipboardAction>[],
      },
      if (edit != null &&
          const {
            ClipboardKind.text,
            ClipboardKind.command,
            ClipboardKind.code,
          }.contains(entry.kind))
        ClipboardAction(edit, l10n.editBeforePasting, () => _edit(entry)),
      for (final (index, format) in formats.indexed)
        ClipboardAction(
          LauncherShortcut(
            const [
              LogicalKeyboardKey.digit1,
              LogicalKeyboardKey.digit2,
              LogicalKeyboardKey.digit3,
              LogicalKeyboardKey.digit4,
            ][index],
            alt: true,
          ),
          l10n.pasteInThatFormat,
          () => pasteText(format),
          inPreview: false,
        ),
      if (entry.canPaste && copyOnly != null)
        ClipboardAction(copyOnly, l10n.copyOnly, () => _copy(entry)),
      if (entry.kind != .hidden && pin != null)
        ClipboardAction(
          pin,
          entry.pinned ? l10n.unpin : l10n.pin,
          () => _pin(entry),
          inFooter: true,
          inPreview: false,
        ),
      if (del != null)
        ClipboardAction(
          del,
          entry.kind == .hidden ? l10n.clearNow : l10n.delete,
          () => _delete(entry),
          inFooter: true,
        ),
    ];
  }
}

class ClipboardAction {
  const ClipboardAction(
    this.binding,
    this.label,
    this.run, {
    this.inFooter = false,
    this.inPreview = true,
  });

  final LauncherShortcut binding;
  final String label;
  final Future<void> Function() run;
  final bool inFooter;
  final bool inPreview;

  bool matches(
    LogicalKeyboardKey key, {
    required bool ctrl,
    required bool shift,
    required bool alt,
    bool meta = false,
  }) => binding.matchesPressed(
    key,
    ctrl: ctrl,
    shift: shift,
    alt: alt,
    meta: meta,
  );

  RemyaKeyHint get hint => RemyaKeyHint(binding.keycaps, label: label);
}
