part of 'clipboard_launcher.dart';

extension _LauncherDialogs on _ClipboardLauncherState {
  Future<void> _showAppInfo(String text) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.packageInfo),
      content: SingleChildScrollView(child: SelectableText(text)),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    ),
  );

  Future<String?> _askWorkspace() async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => const _WorkspaceDialog(),
    );
    if (mounted) _searchFocus.requestFocus();
    return value;
  }

  Future<void> _clear() => _perform(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.clearClipboardHistory),
        content: Text(l10n.thisRemovesAllRemyaLauncherHistoryIncluding),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.clearHistory),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.client.clear();
    await _refresh();
    if (mounted) _rebuild(() => _status = l10n.clipboardHistoryCleared);
  });

  Future<String?> _editText(String initial) async {
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (context) => _EditDialog(initial),
    );
  }

  String? _shownCommandPreviewFor(ClipboardEntry entry) =>
      mounted && _inClipboard && _selectedId == entry.id
      ? _shownCommandPreview
      : null;

  Future<bool> _confirmCommand(String command, {required bool escaped}) async {
    if (!mounted) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const .symmetric(horizontal: 16, vertical: 24),
        title: Text(l10n.reviewClipboardCommand),
        content: SizedBox(
          width: 480,
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            spacing: 12,
            children: [
              if (escaped)
                Text(l10n.invisibleCharactersAndBackslashesAreEscaped),
              SelectableText(
                command,
                style: RemyaFonts.of(context).monospace,
                textDirection: .ltr,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.runInTerminal),
          ),
        ],
      ),
    );
    return mounted && confirmed == true;
  }
}

class _WorkspaceDialog extends StatefulWidget {
  const _WorkspaceDialog();

  @override
  State<_WorkspaceDialog> createState() => _WorkspaceDialogState();
}

class _WorkspaceDialogState extends State<_WorkspaceDialog> {
  final _form = GlobalKey<FormState>();
  String _value = '';

  void _submit() {
    if (_form.currentState!.validate()) Navigator.pop(context, _value.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(l10n.openOnWorkspace2),
    content: Form(
      key: _form,
      child: TextFormField(
        autofocus: true,
        keyboardType: .number,
        decoration: InputDecoration(labelText: l10n.workspaceNumber),
        onChanged: (value) => _value = value,
        onFieldSubmitted: (_) => _submit(),
        validator: (value) => (int.tryParse(value?.trim() ?? '') ?? 0) > 0
            ? null
            : l10n.enterAPositiveWorkspaceNumber,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(l10n.open)),
    ],
  );
}

class _EditDialog extends StatefulWidget {
  const _EditDialog(this.initial);

  final String initial;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _editor = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(l10n.editBeforePasting),
    content: SizedBox(
      width: 480,
      child: TextField(
        autofocus: true,
        controller: _editor,
        minLines: 3,
        maxLines: 10,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _editor.text),
        child: Text(l10n.paste),
      ),
    ],
  );
}
