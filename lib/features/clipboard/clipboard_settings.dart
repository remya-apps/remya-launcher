import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../l10n/l10n.dart';
import '../apps/apps_client.dart';
import '../apps/apps_settings.dart';
import '../emoji/emoji_settings.dart';
import '../files/files_client.dart';
import '../files/files_settings.dart';
import '../launcher/startup_settings.dart';
import '../shortcuts/shortcuts_settings.dart';
import '../web/web_client.dart';
import '../web/web_settings.dart';
import 'clipboard_client.dart';
import 'clipboard_policy.dart';

const _repository = 'https://github.com/remyhuang03/remya-launcher';
const _appIcon = 'assets/icons/app_icon.svg';

/// The undecorated settings window's native close and move requests.
const _window = MethodChannel('top.remya.launcher/window');

/// The Launcher settings window.
class ClipboardSettingsWindow extends StatefulWidget {
  const ClipboardSettingsWindow({
    super.key,
    this.initialPage,
    this.client,
    this.clipboard = const ClipboardClient(),
    this.apps,
    this.web,
    this.files,
  });

  /// Initial settings page id; null or empty opens Clipboard.
  final String? initialPage;

  /// Null connects to the session bus and closes it with the window.
  final SettingsClient? client;
  final ClipboardClient clipboard;
  final AppsClient? apps;
  final WebClient? web;
  final FilesClient? files;

  @override
  State<ClipboardSettingsWindow> createState() =>
      _ClipboardSettingsWindowState();
}

class _ClipboardSettingsWindowState extends State<ClipboardSettingsWindow> {
  late final SettingsClient _client = widget.client ?? SettingsClient();
  late final AppsClient _apps = widget.apps ?? AppsClient();
  late final WebClient _web = widget.web ?? WebClient();
  FilesClient? _ownedFiles;
  FilesClient get _files => widget.files ?? (_ownedFiles ??= FilesClient());
  late final _controller = ClipboardPolicyController(
    client: _client,
    clipboard: widget.clipboard,
  )..start();
  final _version = remyaAppVersion();
  late String _selected = switch (widget.initialPage) {
    null || '' => 'clipboard',
    final page => page,
  };

  @override
  void dispose() {
    _controller.dispose();
    if (widget.client == null) unawaited(_client.close());
    if (widget.apps == null) unawaited(_apps.close());
    if (widget.web == null) unawaited(_web.close());
    _ownedFiles?.close();
    super.dispose();
  }

  void _select(String id) => setState(() => _selected = id);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      RemyaTitleBar(
        icon: SvgPicture.asset(_appIcon),
        title: l10n.remyaLauncherSettings,
        dragArea: (child) => GestureDetector(
          behavior: .opaque,
          onPanStart: (_) => unawaited(_window.invokeMethod<void>('beginMove')),
          child: child,
        ),
        onClose: () => unawaited(_window.invokeMethod<void>('close')),
      ),
      Expanded(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => RemyaSettingsScaffold(
            selected: _selected,
            onSelected: _select,
            loading:
                _selected == 'clipboard' &&
                _controller.busy &&
                _controller.policy == null,
            onBack: _selected == 'licenses' ? () => _select('about') : null,
            pages: [
              startupSettingsPage(_client),
              shortcutsSettingsPage(_client),
              RemyaSettingsPage(
                id: 'clipboard',
                title: l10n.clipboard,
                icon: Icons.content_paste_rounded,
                category: .system,
                builder: (_) => _ClipboardPage(controller: _controller),
              ),
              appsSettingsPage(_apps),
              webSettingsPage(_web),
              filesSettingsPage(_client, files: _files),
              emojiSettingsPage(_client),
              remyaMaterialThemePage(client: _client),
              remyaLanguagePage(client: _client),
            ],
            footerPages: [
              RemyaSettingsPage(
                id: 'about',
                title: l10n.about,
                icon: Icons.info_outline_rounded,
                tabs: false,
                children: [
                  RemyaSettingsPage(
                    id: 'about',
                    title: l10n.about,
                    icon: Icons.info_outline_rounded,
                    builder: (_) => _AboutPage(
                      version: _version,
                      onLicenses: () => _select('licenses'),
                    ),
                  ),
                  RemyaSettingsPage(
                    id: 'licenses',
                    title: l10n.licenses,
                    icon: Icons.description_outlined,
                    fill: true,
                    builder: (_) => const RemyaLicensesView(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _AboutPage extends StatelessWidget {
  const _AboutPage({required this.version, required this.onLicenses});

  final Future<String?> version;
  final VoidCallback onLicenses;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      FutureBuilder(
        future: version,
        builder: (context, snapshot) => RemyaAboutHeader(
          icon: SvgPicture.asset(
            _appIcon,
            semanticsLabel: l10n.remyaLauncherApplicationIcon,
          ),
          name: 'Remy\'a Launcher',
          version: snapshot.data,
        ),
      ),
      RemyaAboutLinks(repository: _repository, onLicenses: onLicenses),
    ],
  );
}

class _ClipboardPage extends StatelessWidget {
  const _ClipboardPage({required this.controller});

  final ClipboardPolicyController controller;

  bool get _canChange =>
      !controller.busy &&
      controller.policyError == null &&
      controller.policy != null;

  Future<void> _changeLimit(
    BuildContext context,
    _Limit limit,
    int current,
  ) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _LimitDialog(limit: limit, current: current),
    );
    if (value == null || !_canChange || value == current) return;
    await (limit == .maxItems
        ? controller.setMaxItems(value)
        : controller.setRetentionDays(value));
  }

  Future<void> _clearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_rounded),
        title: Text(l10n.clearClipboardHistory),
        content: Text(l10n.thisRemovesEveryEntryFromRemyaLaunchers),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.clearHistory),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (await controller.clearHistory() && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.clipboardHistoryCleared2)));
    }
  }

  Widget _limit(BuildContext context, _Limit limit, int? value) =>
      SettingsButton(
        onPressed: value == null || !_canChange
            ? null
            : () => _changeLimit(context, limit, value),
        label: value == null ? l10n.unavailable : limit.format(value),
      );

  @override
  Widget build(BuildContext context) {
    final policy = controller.policy;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if (controller.policyError case final error?)
          SettingsErrorCard(
            message: policy == null
                ? l10n.remyaCoreCannotProvideTheClipboardPolicyWithError(
                    error: error,
                  )
                : l10n.remyaCoreCannotProvideTheClipboardPolicyShowingTheLastValuesRead(
                    error: error,
                  ),
            onRetry: controller.busy ? null : controller.refresh,
          ),
        if (controller.historyError case final error?)
          SettingsErrorCard(
            message: l10n.clipboardHistoryServiceError(error: error),
            actionLabel: null,
          ),
        SettingsGroup(
          title: l10n.history,
          children: [
            SettingRow(
              id: clipboardHistoryKey,
              label: SettingLabel(
                l10n.clipboardHistory,
                description: l10n.recordNewItemsInRemyaLauncherTurning,
              ),
              control: policy == null
                  ? Text(l10n.unavailable)
                  : Switch(
                      value: policy.enabled,
                      onChanged: _canChange ? controller.setEnabled : null,
                    ),
            ),
            // Limits only apply while history records new items.
            if (policy?.enabled ?? true) ...[
              SettingRow(
                id: clipboardMaxItemsKey,
                label: SettingLabel(
                  _Limit.maxItems.title,
                  description: l10n.aLowerLimitImmediatelyRemovesTheOldest,
                ),
                control: _limit(context, .maxItems, policy?.maxItems),
              ),
              SettingRow(
                id: clipboardRetentionDaysKey,
                label: SettingLabel(
                  _Limit.retentionDays.title,
                  description:
                      l10n.aShorterPeriodImmediatelyRemovesUnpinnedItems,
                ),
                control: _limit(context, .retentionDays, policy?.retentionDays),
              ),
            ],
            SettingRow(
              id: 'clear-history',
              label: SettingLabel(
                l10n.clearClipboardHistory2,
                description: l10n.removeEverySavedItemIncludingPinnedItems,
              ),
              control: SettingsButton(
                variant: .destructive,
                onPressed: controller.busy
                    ? null
                    : () => _clearHistory(context),
                label: l10n.clearHistory,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

enum _Limit {
  maxItems(5000),
  retentionDays(365);

  const _Limit(this.max);

  final int max;

  String get title => switch (this) {
    .maxItems => l10n.maximumHistoryItems,
    .retentionDays => l10n.retentionPeriod,
  };

  String format(int value) => switch (this) {
    .maxItems => l10n.itemCount(count: value),
    .retentionDays => l10n.days(count: value),
  };

  String get prompt => switch (this) {
    .maxItems => l10n.enterItems(count: max),
    .retentionDays => l10n.enterDays(count: max),
  };
}

class _LimitDialog extends StatefulWidget {
  const _LimitDialog({required this.limit, required this.current});

  final _Limit limit;
  final int current;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  final _form = GlobalKey<FormState>();
  late int? _value = widget.current;

  void _submit() {
    if (_form.currentState!.validate()) Navigator.pop(context, _value);
  }

  @override
  Widget build(BuildContext context) {
    final limit = widget.limit;
    return AlertDialog(
      title: Text(limit.title),
      content: Form(
        key: _form,
        child: TextFormField(
          autofocus: true,
          initialValue: '${widget.current}',
          keyboardType: .number,
          decoration: InputDecoration(labelText: limit.prompt),
          onChanged: (text) => _value = int.tryParse(text),
          onFieldSubmitted: (_) => _submit(),
          validator: (text) {
            final value = int.tryParse(text ?? '');
            return value == null || value < 1 || value > limit.max
                ? l10n.enterAWholeNumber(min: 1, max: limit.max)
                : null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.setLimit)),
      ],
    );
  }
}
