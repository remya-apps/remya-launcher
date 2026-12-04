import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/app.dart';
import 'package:remya_launcher/features/emoji/emoji_settings.dart';
import 'package:remya_launcher/features/launcher/startup_mode.dart';
import 'package:remya_launcher/features/launcher/startup_settings.dart';
import 'package:remya_launcher/main.dart';
import 'package:remya_ui/settings_ui.dart';

import 'helpers/launcher_test_helpers.dart';

void main() {
  test('parseSettingsPage accepts registered pages and an empty page', () {
    expect(parseSettingsPage(const []), isNull);
    expect(parseSettingsPage(const ['--clipboard']), isNull);
    expect(parseSettingsPage(const ['--settings']), '');
    expect(parseSettingsPage(const ['--settings', '--clipboard']), '');
    expect(parseSettingsPage(const ['--settings', 'clipboard']), 'clipboard');
    expect(
      parseSettingsPage(const ['--settings', 'startup']),
      startupSettingsPageId,
    );
    expect(
      parseSettingsPage(const ['--settings', emojiSettingsPageId]),
      emojiSettingsPageId,
    );
    expect(
      parseSettingsPage(const ['--settings', remyaMaterialThemePageId]),
      remyaMaterialThemePageId,
    );
    expect(
      () => parseSettingsPage(const ['--settings', 'unknown']),
      throwsArgumentError,
    );
  });

  testWidgets('Startup settings use the Core preference and follow changes', (
    tester,
  ) async {
    final core = createLauncherSettingsClient();
    addTearDown(core.signals.close);
    addTearDown(core.owners.close);
    await tester.binding.setSurfaceSize(const Size(760, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RemyaLauncherApp(
        settingsPage: startupSettingsPageId,
        settingsClient: core,
      ),
    );
    await tester.pumpAndSettle();
    bool? selection() => tester
        .widget<SettingsSegmentedButton<bool>>(
          find.byType(SettingsSegmentedButton<bool>),
        )
        .selected;
    expect(selection(), isFalse);

    core.values[residentStartupKey] = true;
    core.signals.add((topic: 'remya-launcher.$residentStartupKey', value: {}));
    await tester.pumpAndSettle();
    expect(selection(), isTrue);

    await tester.tap(find.text('On demand'));
    await tester.pumpAndSettle();
    expect(core.writes.single, ['remya-launcher.$residentStartupKey', 'false']);
    expect(selection(), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Emoji settings use Core for both opt-in preferences', (
    tester,
  ) async {
    final core = createLauncherSettingsClient();
    addTearDown(core.signals.close);
    addTearDown(core.owners.close);
    await tester.binding.setSurfaceSize(const Size(960, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      RemyaLauncherApp(
        settingsPage: emojiSettingsPageId,
        settingsClient: core,
        clipboardClient: StubClipboardClient(),
      ),
    );
    await tester.pumpAndSettle();

    Finder toggle(String key) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(toggle(emojiAutoPasteKey)).value, isFalse);
    expect(tester.widget<Switch>(toggle(emojiRecentsKey)).value, isFalse);

    await tester.tap(toggle(emojiAutoPasteKey));
    await tester.pumpAndSettle();
    expect(core.writes.single, ['remya-launcher.$emojiAutoPasteKey', 'true']);
    expect(tester.widget<Switch>(toggle(emojiAutoPasteKey)).value, isTrue);

    core.values[emojiRecentsKey] = true;
    core.signals.add((topic: 'remya-launcher.$emojiRecentsKey', value: {}));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle(emojiRecentsKey)).value, isTrue);

    await tester.tap(toggle(emojiRecentsKey));
    await tester.pumpAndSettle();
    expect(core.writes.last, ['remya-launcher.$emojiRecentsKey', 'false']);
    expect(tester.widget<Switch>(toggle(emojiRecentsKey)).value, isFalse);

    core.values[emojiRecentsKey] = 'invalid';
    core.signals.add((topic: 'remya-launcher.$emojiRecentsKey', value: {}));
    await tester.pumpAndSettle();
    expect(find.textContaining('invalid $emojiRecentsKey'), findsOne);
    expect(tester.widget<Switch>(toggle(emojiRecentsKey)).value, isFalse);
    expect(tester.widget<Switch>(toggle(emojiRecentsKey)).onChanged, isNull);

    await tester.tap(find.text('Clear recents'));
    await tester.pumpAndSettle();
    expect(find.text('Clear recent emoji?'), findsOne);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'settings routing preserves Clipboard first and opens Material theme',
    (tester) async {
      final core = createLauncherSettingsClient();
      final clipboard = StubClipboardClient();
      addTearDown(core.signals.close);
      addTearDown(core.owners.close);
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        RemyaLauncherApp(
          settingsPage: '',
          settingsClient: core,
          clipboardClient: clipboard,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('content-clipboard')), findsOne);
      final clipboardIcon = tester.widget<RemyaSidebarIcon>(
        find.descendant(
          of: find.byKey(const ValueKey('nav-clipboard')),
          matching: find.byType(RemyaSidebarIcon),
        ),
      );
      expect(clipboardIcon.category, RemyaSettingsCategory.system);
      final themeIcon = tester.widget<RemyaSidebarIcon>(
        find.descendant(
          of: find.byKey(const ValueKey('nav-$remyaMaterialThemePageId')),
          matching: find.byType(RemyaSidebarIcon),
        ),
      );
      expect(themeIcon.category, RemyaSettingsCategory.personalization);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nav-about')),
          matching: find.byType(RemyaSidebarIcon),
        ),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('nav-$remyaMaterialThemePageId')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('content-$remyaMaterialThemePageId')),
        findsOne,
      );
      expect(find.text('Changes apply to all Remy\'a apps.'), findsOne);
      expect(find.text('Theme mode'), findsOne);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        RemyaLauncherApp(
          settingsPage: remyaMaterialThemePageId,
          settingsClient: core,
          clipboardClient: clipboard,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('content-$remyaMaterialThemePageId')),
        findsOne,
      );
      expect(find.text('Changes apply to all Remy\'a apps.'), findsOne);

      await tester.tap(find.byKey(const ValueKey('nav-clipboard')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('content-clipboard')), findsOne);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
