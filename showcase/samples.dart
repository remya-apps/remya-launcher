import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_file_icons/remya_file_icons.dart';
import 'package:remya_launcher/features/apps/apps_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_policy.dart';
import 'package:remya_launcher/features/emoji/emoji_results.dart';
import 'package:remya_launcher/features/emoji/emoji_search.dart';
import 'package:remya_launcher/features/files/files_client.dart';
import 'package:remya_launcher/features/launcher/launcher_controls.dart';
import 'package:remya_launcher/features/launcher/launcher_panel.dart';
import 'package:remya_launcher/features/web/web_client.dart';
import 'package:remya_ui/remya_ui.dart';

import 'support.dart';

/// Loads system fonts (display, monospace, emoji, symbol fallback) and
/// Launcher's Material Icon Theme manifest for showcase scenes.
Future<void> loadLauncherShowcaseAssets(WidgetTester tester) async {
  await loadShowcaseFonts(tester);
  await tester.runAsync(() async {
    await _loadFontFamily('JetBrains Mono', ['JetBrains Mono', 'monospace']);
    await _loadFontFamily('Noto Color Emoji', ['Noto Color Emoji', 'emoji']);
    await _loadFontFamily('sans-serif', ['DejaVu Sans', 'sans-serif']);
    await FileIconAssets.ensureLoaded();
  });
}

Future<void> _loadFontFamily(String family, List<String> queries) async {
  for (final query in queries) {
    final result = await Process.run('env', [
      '-u',
      'FONTCONFIG_FILE',
      'fc-match',
      '--format=%{file}',
      query,
    ]);
    final path = (result.stdout as String).trim();
    if (path.isNotEmpty && File(path).existsSync()) {
      final bytes = ByteData.sublistView(await File(path).readAsBytes());
      await (FontLoader(family)..addFont(Future.value(bytes))).load();
      return;
    }
  }
}

/// Applies the launcher's typography and source seed on top of the shared Remya
/// theme, matching `lib/app.dart`.
ThemeData launcherTheme(Brightness brightness, {Color? seed}) {
  final shared = showcaseTheme(brightness, seed: seed);
  final base = shared.theme(brightness);
  final colors = base.colorScheme;
  return base.copyWith(
    extensions: [...base.extensions.values, RemyaSourceSeed(shared.seedColor)],
    textTheme: base.textTheme.merge(
      TextTheme(
        bodyMedium: TextStyle(letterSpacing: 0, color: colors.onSurface),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 16 / 12,
          letterSpacing: 0,
          color: colors.onSurfaceVariant,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          height: 14 / 11,
          fontWeight: .w600,
          letterSpacing: .6,
          color: colors.onSurfaceVariant,
        ),
      ),
    ),
  );
}

/// Transparent-canvas app wrapper for floating Launcher panel scenes.
Widget launcherPanelApp({
  required Brightness brightness,
  required Widget child,
  EdgeInsets padding = const .all(24),
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: launcherTheme(brightness),
  home: Scaffold(
    backgroundColor: Colors.transparent,
    body: Center(
      child: Padding(padding: padding, child: child),
    ),
  ),
);

/// Whole-window app wrapper for Launcher Settings scenes.
Widget launcherSettingsApp({
  required Brightness brightness,
  required Widget child,
}) {
  final theme = showcaseTheme(brightness).theme(brightness);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const .all(16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: .circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .28),
                blurRadius: 16,
              ),
            ],
          ),
          child: ClipRRect(borderRadius: .circular(16), child: child),
        ),
      ),
    ),
  );
}

/// Characters scope panel showcasing shared emoji and Unicode symbol search.
Widget charactersPanel() => Builder(
  builder: (context) => LauncherPanel(
    scope: .emoji,
    search: LauncherSearchField(
      scope: .emoji,
      initialQuery: 'arrow',
      autofocus: true,
      trailing: Text('6 matches', style: Theme.of(context).textTheme.bodySmall),
    ),
    body: EmojiResults(
      results: const [
        EmojiResult(
          emoji: '➡️',
          name: 'right arrow',
          group: 'Symbols',
          codePoints: 'U+27A1 U+FE0F',
          matchedTerm: 'arrow',
        ),
        EmojiResult(
          emoji: '→',
          name: 'rightwards arrow',
          group: 'Arrows',
          codePoints: 'U+2192',
          matchedTerm: 'arrow',
          kind: .symbol,
        ),
        EmojiResult(
          emoji: '⇒',
          name: 'rightwards double arrow',
          group: 'Arrows',
          codePoints: 'U+21D2',
          matchedTerm: 'implies',
          kind: .symbol,
        ),
        EmojiResult(
          emoji: '↵',
          name: 'downwards arrow with corner leftwards',
          group: 'Arrows',
          codePoints: 'U+21B5',
          matchedTerm: 'return',
          kind: .symbol,
        ),
        EmojiResult(
          emoji: '🏹',
          name: 'bow and arrow',
          group: 'Objects',
          codePoints: 'U+1F3F9',
          matchedTerm: 'arrow',
        ),
        EmojiResult(
          emoji: '⇄',
          name: 'rightwards arrow over leftwards arrow',
          group: 'Arrows',
          codePoints: 'U+21C4',
          matchedTerm: 'swap',
          kind: .symbol,
        ),
      ],
      selectedIndex: 0,
      onCopy: (_) {},
      onVariants: (_) {},
      onSelected: (_) {},
      hasVariants: (item) => item.emoji == '➡️',
    ),
    footer: const LauncherFooter(
      leading: [
        RemyaKeyHint(['↵'], label: 'Copy'),
        RemyaKeyHint(['Ctrl', '↵'], label: 'Paste'),
        RemyaKeyHint(['→'], label: 'Variants'),
      ],
      trailing: [
        RemyaKeyHint(['Esc'], label: 'Back'),
      ],
    ),
  ),
);

/// In-memory [SettingsClient] fake for the Settings showcase scene.
class ShowcaseSettingsClient extends SettingsClient {
  ShowcaseSettingsClient({Map<String, Object?>? values})
    : _values = {
        clipboardHistoryKey: true,
        clipboardMaxItemsKey: 200,
        clipboardRetentionDaysKey: 30,
        ...?values,
      };

  final Map<String, Object?> _values;

  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  @override
  Stream<bool> get serviceAvailableChanges => const Stream.empty();

  @override
  Future<void> close() async {}

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    final id = arguments.first;
    final key = id.startsWith('$clipboardAppId.')
        ? id.substring('$clipboardAppId.'.length)
        : id;
    if (method == 'Get' && id == 'input') {
      return {
        'shortcuts': [
          {
            'keys': 'SUPER + SUPER_L',
            'modifiers': ['SUPER'],
            'description': 'Remya: Toggle launcher',
            'release': true,
          },
          {
            'keys': 'SUPER + V',
            'modifiers': ['SUPER'],
            'label': 'V',
            'description': 'Remya: Open clipboard history',
          },
          {
            'keys': 'SUPER + period',
            'modifiers': ['SUPER'],
            'label': '.',
            'description': 'Remya: Open characters',
          },
        ],
      };
    }
    if (method == 'Get') {
      return {'id': id, 'availability': 'available', 'value': _values[key]};
    }
    throw UnsupportedError('ShowcaseSettingsClient does not support $method');
  }
}

class ShowcaseClipboardClient extends ClipboardClient {
  const ShowcaseClipboardClient();

  @override
  Future<void> clear() async {}
}

class ShowcaseAppsClient extends AppsClient {
  @override
  Future<void> close() async {}
}

class ShowcaseWebClient extends WebClient {
  @override
  Future<void> close() async {}
}

class ShowcaseFilesClient extends FilesClient {
  @override
  Future<void> close() async {}
}
