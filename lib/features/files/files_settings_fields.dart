part of 'files_settings.dart';

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _formatBytesLabel(int bytes) {
  const kib = 1024;
  const mib = 1024 * 1024;
  if (bytes >= mib) {
    final formatted = bytes % mib == 0
        ? '${bytes ~/ mib}'
        : (bytes / mib).toStringAsFixed(1);
    return '$formatted MiB ($bytes B)';
  }
  if (bytes >= kib) {
    final formatted = bytes % kib == 0
        ? '${bytes ~/ kib}'
        : (bytes / kib).toStringAsFixed(1);
    return '$formatted KiB ($bytes B)';
  }
  return '$bytes B';
}

enum _ListField {
  roots('roots', minItems: 1, maxItems: FilesPreferences.maxRoots),
  exclusions(
    'exclusions',
    minItems: 0,
    maxItems: FilesPreferences.maxExclusions,
  );

  const _ListField(this.key, {required this.minItems, required this.maxItems});

  final String key;
  final int minItems;
  final int maxItems;

  String get title => switch (this) {
    .roots => l10n.searchRoots,
    .exclusions => l10n.excludedPaths,
  };

  String get description => switch (this) {
    .roots => l10n.foldersSearchedByLauncherOneAbsolutePath,
    .exclusions => l10n.literalLocalPathsSkippedDuringSearchOne,
  };

  String get inputLabel => switch (this) {
    .roots => l10n.foldersOnePerLine,
    .exclusions => l10n.excludedPathsOnePerLine,
  };

  String get helperText => switch (this) {
    .roots => l10n.enterOneAbsolutePathOrPathPer,
    .exclusions => l10n.enterOneLiteralAbsolutePathOrPath,
  };

  String summary(List<String> items) => switch (this) {
    roots =>
      items.length == 1 ? items.single : l10n.folderCount(count: items.length),
    exclusions =>
      items.isEmpty
          ? l10n.none
          : items.length == 1
          ? items.single
          : l10n.pathCount(count: items.length),
  };

  String? validateItems(List<String> items) {
    if (items.length < minItems) {
      return l10n.enterAtLeastOneRootPath;
    }
    if (items.length > maxItems) {
      return l10n.enterAtMost(count: maxItems);
    }
    if (items.toSet().length != items.length) {
      return l10n.removeDuplicateEntries;
    }
    for (final item in items) {
      final ok = switch (this) {
        roots => FilesPreferences.isValidRootPath(item),
        exclusions => FilesPreferences.isValidExclusion(item),
      };
      if (!ok) {
        return switch (this) {
          roots => l10n.eachRootMustBeAnAbsolutePath,
          exclusions => l10n.excludedPathRule(
            count: FilesPreferences.maxExclusionLength,
          ),
        };
      }
    }
    return null;
  }
}

enum _NumberField {
  contentsMaxBytes(
    'contents_max_bytes',
    FilesPreferences.minBytesLimit,
    FilesPreferences.maxContentsBytes,
  ),
  resultLimit(
    'result_limit',
    FilesPreferences.minResultLimit,
    FilesPreferences.maxResultLimit,
  ),
  retentionDays('retention_days', 1, FilesPreferences.maxRetentionDays),
  maxRecordsPerKind(
    'max_records_per_kind',
    1,
    FilesPreferences.maxHistoryRecords,
  ),
  textMaxBytes(
    'text_max_bytes',
    FilesPreferences.minBytesLimit,
    FilesPreferences.maxTextPreviewBytes,
  ),
  imageMaxBytes(
    'image_max_bytes',
    FilesPreferences.minBytesLimit,
    FilesPreferences.maxImagePreviewBytes,
  );

  const _NumberField(this.key, this.min, this.max);

  final String key;
  final int min;
  final int max;

  String get title => switch (this) {
    .contentsMaxBytes => l10n.contentSearchSizeLimit,
    .resultLimit => l10n.resultLimit,
    .retentionDays => l10n.retentionPeriod,
    .maxRecordsPerKind => l10n.maximumRecordsPerKind,
    .textMaxBytes => l10n.textPreviewSizeLimit,
    .imageMaxBytes => l10n.imagePreviewSizeLimit,
  };

  String get description => switch (this) {
    .contentsMaxBytes => l10n.skipSearchingFileContentsForFilesLarger,
    .resultLimit => l10n.maximumNumberOfFileResultsReturnedPer,
    .retentionDays => l10n.howManyDaysLocalFileAndFolder,
    .maxRecordsPerKind => l10n.maximumNumberOfFileEntriesAndDirectory,
    .textMaxBytes => l10n.maximumFileSizeInBytesLoadedInto,
    .imageMaxBytes => l10n.maximumFileSizeInBytesDecodedFor,
  };

  String get inputLabel => switch (this) {
    .contentsMaxBytes => l10n.sizeInBytes,
    .resultLimit => l10n.maximumResults,
    .retentionDays => l10n.days2,
    .maxRecordsPerKind => l10n.maximumRecords,
    .textMaxBytes => l10n.sizeInBytes,
    .imageMaxBytes => l10n.sizeInBytes,
  };

  String format(int value) => switch (this) {
    .resultLimit => l10n.resultCount(count: value),
    .retentionDays => l10n.days(count: value),
    .maxRecordsPerKind => l10n.recordCount(count: value),
    _ => _formatBytesLabel(value),
  };

  String helperText(int current) => switch (this) {
    .resultLimit => l10n.enterResults(min: min, max: max),
    .retentionDays => l10n.enterDaysRange(min: min, max: max),
    .maxRecordsPerKind => l10n.enterRecords(min: min, max: max),
    _ => l10n.enterBytes(
      min: min,
      max: max,
      current: _formatBytesLabel(current),
    ),
  };
}

enum _TextField {
  editor('editor'),
  terminal('terminal'),
  fileManager('file_manager');

  const _TextField(this.key);

  final String key;

  String get title => switch (this) {
    .editor => l10n.editor,
    .terminal => l10n.terminal,
    .fileManager => l10n.fileManager,
  };

  String get description => switch (this) {
    .editor => l10n.executableNameOrAbsolutePathnameNoArguments,
    .terminal =>
      l10n.executableNameOrAbsolutePathnameNoArgumentsOrShellCommandLeaveEmpty,
    .fileManager =>
      l10n.executableNameOrAbsolutePathnameNoArgumentsOrShellCommandLeaveEmpty,
  };

  String get inputLabel => switch (this) {
    .editor => l10n.editorExecutableOrPath,
    .terminal => l10n.terminalExecutableOrPath,
    .fileManager => l10n.fileManagerExecutableOrPath,
  };

  String get helperText => switch (this) {
    .editor => l10n.enterAnExecutableNameForExampleNvim,
    .terminal => l10n.enterAnExecutableNameForExampleKitty,
    .fileManager => l10n.enterAnExecutableNameForExampleNautilus,
  };

  String get invalidMessage => l10n.enterAnExecutableNameWithoutSpacesOr;
}

/// A tonal picker trigger that keeps long values from filling the row.
class _ValueButton extends StatelessWidget {
  const _ValueButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: SettingsButton(label: label, onPressed: onPressed),
  );
}

class _LineListDialog extends StatefulWidget {
  const _LineListDialog({required this.spec, required this.current});

  final _ListField spec;
  final List<String> current;

  @override
  State<_LineListDialog> createState() => _LineListDialogState();
}

class _LineListDialogState extends State<_LineListDialog> {
  final _form = GlobalKey<FormState>();
  late String _text = widget.current.join('\n');

  List<String> _parse(String raw) => raw
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _parse(_text));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.spec.title),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _form,
        child: TextFormField(
          autofocus: true,
          initialValue: _text,
          minLines: 4,
          maxLines: 10,
          keyboardType: .multiline,
          decoration: InputDecoration(
            labelText: widget.spec.inputLabel,
            helperText: widget.spec.helperText,
            helperMaxLines: 3,
          ),
          onChanged: (value) => _text = value,
          validator: (text) => widget.spec.validateItems(_parse(text ?? '')),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(l10n.save)),
    ],
  );
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({required this.spec, required this.current});

  final _NumberField spec;
  final int current;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  final _form = GlobalKey<FormState>();
  late int? _value = widget.current;

  void _submit() {
    if (_form.currentState!.validate()) Navigator.pop(context, _value);
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return AlertDialog(
      title: Text(spec.title),
      content: Form(
        key: _form,
        child: TextFormField(
          autofocus: true,
          initialValue: '${widget.current}',
          keyboardType: .number,
          decoration: InputDecoration(
            labelText: spec.inputLabel,
            helperText: spec.helperText(widget.current),
            helperMaxLines: 2,
          ),
          onChanged: (text) => _value = int.tryParse(text.trim()),
          onFieldSubmitted: (_) => _submit(),
          validator: (text) {
            final value = int.tryParse(text?.trim() ?? '');
            return value == null || value < spec.min || value > spec.max
                ? l10n.enterAWholeNumber(min: spec.min, max: spec.max)
                : null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.spec, required this.current});

  final _TextField spec;
  final String current;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _form = GlobalKey<FormState>();
  late String _text = widget.current;

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return AlertDialog(
      title: Text(spec.title),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: TextFormField(
            autofocus: true,
            initialValue: _text,
            keyboardType: .text,
            decoration: InputDecoration(
              labelText: spec.inputLabel,
              helperText: spec.helperText,
              helperMaxLines: 3,
            ),
            onChanged: (value) => _text = value,
            onFieldSubmitted: (_) => _submit(),
            validator: (text) =>
                FilesPreferences.isValidActionTarget((text ?? '').trim())
                ? null
                : spec.invalidMessage,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
