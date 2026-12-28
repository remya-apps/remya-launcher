import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_file_icons/remya_file_icons.dart';
import 'package:remya_ui/preview_ui.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import 'app.dart';
import 'features/apps/apps_client.dart';
import 'features/clipboard/clipboard_platform.dart';
import 'features/emoji/emoji_settings.dart';
import 'features/files/files_client.dart';
import 'features/files/files_preferences.dart';
import 'features/launcher/launcher_controls.dart';
import 'features/launcher/startup_settings.dart';
import 'features/preview/launcher_examples.dart';
import 'features/shortcuts/shortcuts_preferences.dart';
import 'features/web/web_client.dart';

/// Parses the optional `--settings [page]` launch argument.
String? parseSettingsPage(List<String> arguments) {
  final settingsIndex = arguments.indexOf('--settings');
  final settingsPage = settingsIndex < 0
      ? null
      : settingsIndex + 1 < arguments.length &&
            !arguments[settingsIndex + 1].startsWith('--')
      ? arguments[settingsIndex + 1]
      : '';
  if (settingsPage != null &&
      ![
        '',
        'clipboard',
        startupSettingsPageId,
        shortcutsSettingsPageId,
        'apps',
        'apps-preferences',
        'hidden-apps',
        'web',
        'files',
        ...FilesPreferences.ids,
        emojiSettingsPageId,
        remyaMaterialThemePageId,
        remyaLanguagePageId,
      ].contains(settingsPage)) {
    throw ArgumentError.value(settingsPage, 'page', 'Unknown settings page');
  }
  return settingsPage;
}

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Remy\'a Launcher',
    ], await rootBundle.loadString('LICENSE'));
    yield LicenseEntryWithLineBreaks([
      'Google Material Symbols',
    ], await rootBundle.loadString('assets/licenses/material-symbols.txt'));
    yield LicenseEntryWithLineBreaks([
      'Material Icon Theme',
    ], await rootBundle.loadString(FileIconAssets.licenseAsset));
  });
  final examples = {
    for (final example in LauncherExample.values) example.name: example,
  };
  final preview = arguments
      .where((argument) => argument.startsWith('--preview='))
      .map((argument) => argument.substring('--preview='.length))
      .firstOrNull;
  final example = preview == 'quick-pick'
      ? LauncherExample.quickPick
      : examples[preview];
  final clipboardType = switch (preview) {
    'clipboard-text' => 'text',
    'clipboard-code' => 'code',
    'clipboard-image' => 'image',
    'clipboard-link' => 'link',
    'clipboard-color' => 'color',
    'clipboard-files' => 'files',
    'clipboard-hidden' => 'hidden',
    _ => null,
  };
  final selectedExample = preview == null
      ? null
      : example ?? (clipboardType == null ? .empty : .clipboard);
  final settingsPage = parseSettingsPage(arguments);
  final resident =
      arguments.contains('--resident-session') &&
      selectedExample == null &&
      settingsPage == null;
  final onDemand = !resident && selectedExample == null && settingsPage == null;
  final core = SettingsClient();
  final theme = SettingsThemeController.service(client: core);
  final shortcuts = onDemand ? LauncherShortcutsController(client: core) : null;
  await Future.wait([
    theme.start(),
    RemyaLanguageController(client: core).start(),
    if (shortcuts != null) shortcuts.start(),
    FileIconAssets.ensureLoaded(),
  ]);
  runApp(
    RemyaLauncherApp(
      theme: theme,
      codeHighlighter: RemyaCodeHighlightController.service(core),
      shortcutsController: shortcuts,
      example: selectedExample,
      settingsPage: settingsPage,
      resident: resident,
      appsClient: onDemand ? AppsClient() : null,
      webClient: !resident && selectedExample == null ? WebClient() : null,
      filesClient: onDemand ? FilesClient() : null,
      clipboardType: clipboardType ?? 'command',
      initialScope: arguments.contains('--clipboard')
          ? LauncherScope.clipboard
          : arguments.contains('--characters')
          ? LauncherScope.emoji
          : LauncherScope.all,
      clipboardPlatform: onDemand
          ? await ClipboardPlatform.capture()
          : const ClipboardPlatform(),
    ),
  );
}
