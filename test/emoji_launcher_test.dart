import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_launcher/app.dart';
import 'package:remya_launcher/features/clipboard/clipboard_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';
import 'package:remya_launcher/features/clipboard/clipboard_platform.dart';
import 'package:remya_launcher/features/emoji/emoji_recents.dart';
import 'package:remya_launcher/features/emoji/emoji_results.dart';
import 'package:remya_launcher/features/emoji/emoji_search.dart';
import 'package:remya_launcher/features/emoji/emoji_settings.dart';
import 'package:remya_ui/remya_ui.dart';

import 'helpers/launcher_test_helpers.dart';

final _field = find.byType(TextFormField);
late EmojiCatalog _symbols;

class _Recents extends EmojiRecents {
  var ids = ['U+1F469 U+200D U+1F4BB'];

  @override
  Future<List<String>> read() async => ids;

  @override
  Future<List<String>> record(String id) async =>
      ids = [id, ...ids.where((entry) => entry != id)];
}

class _SystemLanguage extends SettingsClient {
  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async => {
    'version': 1,
    'interface': {'language': method == 'Set' ? arguments.last : 'system'},
  };
}

Future<void> _render(
  WidgetTester tester,
  Future<EmojiCatalog> Function() load, {
  ClipboardClient client = const ClipboardClient(),
  ClipboardPlatform? platform,
  EmojiPreferences preferences = const EmojiPreferences(),
  EmojiRecents? recents,
  Future<EmojiCatalog> Function()? symbols,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ClipboardLauncher(
          client: client,
          platform: platform ?? FakeClipboardPlatform(),
          loadEmojiCatalog: load,
          loadSymbolCatalog: symbols ?? () async => _symbols,
          loadEmojiPreferences: () async => preferences,
          emojiRecents: recents,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _waitForEmoji(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 75));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EmojiCatalog catalog;
  setUpAll(() async {
    catalog = await EmojiCatalog.load();
    _symbols = await EmojiCatalog.loadSymbols();
  });

  testWidgets('Ctrl+8 opens Chars with All, Emoji, and Symbols filters', (
    tester,
  ) async {
    await _render(tester, () async => catalog);
    expect(find.text('Find and copy emoji and symbols'), findsOneWidget);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit8, settle: false);
    await _waitForEmoji(tester);

    expect(find.text('Chars'), findsWidgets);
    final results = tester.widget<EmojiResults>(find.byType(EmojiResults));
    expect(results.results.map((result) => result.kind).toSet(), {
      EmojiResultKind.emoji,
      EmojiResultKind.symbol,
    });
    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyF, settle: false);
    await _waitForEmoji(tester);
    expect(
      tester
          .widget<EmojiResults>(find.byType(EmojiResults))
          .results
          .every((result) => result.kind == EmojiResultKind.emoji),
      isTrue,
    );
    await tester.tap(find.text('Symbols'));
    await _waitForEmoji(tester);
    expect(
      tester.widget<EmojiResults>(find.byType(EmojiResults)).symbols,
      isTrue,
    );
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit1, settle: false);
    await tester.pumpAndSettle();
    expect(find.byType(EmojiResults), findsNothing);
    expect(find.text('Launcher Settings'), findsOneWidget);
  });

  testWidgets('An exact symbol name ranks above partial Emoji matches', (
    tester,
  ) async {
    await _render(tester, () async => catalog);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit8, settle: false);
    await tester.enterText(_field, 'in');
    await _waitForEmoji(tester);
    final results = tester
        .widget<EmojiResults>(find.byType(EmojiResults))
        .results;
    expect(results.take(5).map((item) => item.emoji), contains('∈'));
    expect(results.any((item) => item.kind == .emoji), isTrue);
  });

  testWidgets('A composing prefix is left intact until the IME commits', (
    tester,
  ) async {
    await _render(tester, () async => catalog);
    await tester.showKeyboard(_field);
    const composing = TextEditingValue(
      text: ':猫',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump();
    expect(find.byType(EmojiResults), findsNothing);
    expect(tester.widget<TextFormField>(_field).controller!.text, ':猫');

    tester.testTextInput.updateEditingValue(
      composing.copyWith(composing: TextRange.empty),
    );
    await _waitForEmoji(tester);
    expect(tester.widget<TextFormField>(_field).controller!.text, '猫');
    expect(
      tester.widget<EmojiResults>(find.byType(EmojiResults)).results,
      contains(predicate<EmojiResult>((item) => item.emoji == '🐱')),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(tester.widget<TextFormField>(_field).controller!.text, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.byType(EmojiResults), findsNothing);
  });

  testWidgets('Rapid queries copy only the last selected complete sequence', (
    tester,
  ) async {
    final load = Completer<EmojiCatalog>();
    final clipboard = StubClipboardClient();
    final platform = FakeClipboardPlatform();
    await _render(
      tester,
      () => load.future,
      client: clipboard,
      platform: platform,
    );
    final payloads = <String>[];
    var failPlatformCopy = false;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        if (failPlatformCopy) throw PlatformException(code: 'unavailable');
        payloads.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.enterText(_field, ':cat');
    expect(tester.widget<TextFormField>(_field).controller!.text, 'cat');
    await tester.pump(const Duration(milliseconds: 75));
    await tester.enterText(_field, ':joy:');
    await tester.enterText(_field, '👩‍💻');
    load.complete(catalog);
    await _waitForEmoji(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clipboard.publishedTexts, ['👩‍💻']);
    expect(payloads, isEmpty);
    expect(platform.closeCalls, 1);

    await tester.enterText(_field, '🫹');
    await _waitForEmoji(tester);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('Emoji variants'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Emoji variants'), findsNothing);
    expect(tester.widget<TextFormField>(_field).controller!.text, '🫹');

    await sendCtrlShortcut(tester, LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    clipboard.publishAvailable = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(payloads.last, '🫹🏻');
    // A copy the clipboard service does not own keeps the launcher open.
    expect(platform.closeCalls, 1);
    expect(find.text('Copied. Paste it in the target window.'), findsOneWidget);

    failPlatformCopy = true;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('Could not copy the emoji.'), findsOneWidget);
    expect(payloads, ['🫹🏻']);

    await sendCtrlShortcut(tester, LogicalKeyboardKey.tab, settle: false);
    await tester.pump();
    expect(find.byType(EmojiResults), findsNothing);
  });

  testWidgets('Uses Traditional Chinese on a zh-TW desktop', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('zh', 'TW')];
    final language = RemyaLanguageController(client: _SystemLanguage());
    addTearDown(() async {
      dispatcher.clearLocalesTestValue();
      await language.set('en');
      language.dispose();
    });
    await language.start();
    await tester.pumpWidget(
      RemyaLauncherApp(
        clipboardPlatform: FakeClipboardPlatform(),
        settingsClient: FakeSettingsClient(defaultValue: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(_field, ':');
    await tester.pump();
    expect(find.text('按名稱、情緒或短碼搜尋表情…'), findsOneWidget);
  });

  testWidgets('Only explicit paste sends the copied selection to the target', (
    tester,
  ) async {
    final clipboard = StubClipboardClient();
    final attempted = <String>[];
    final platform = FakeClipboardPlatform(
      canPasteToPrevious: true,
      onPaste: () => attempted.add(clipboard.publishedTexts.last),
    );
    final recents = _Recents();
    await _render(
      tester,
      () async => catalog,
      client: clipboard,
      platform: platform,
      preferences: const EmojiPreferences(autoPaste: true, recents: true),
      recents: recents,
    );
    await tester.enterText(_field, ':');
    await _waitForEmoji(tester);
    final results = tester.widget<EmojiResults>(find.byType(EmojiResults));
    expect(results.results.first.emoji, '👩‍💻');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clipboard.publishedTexts, ['👩‍💻']);
    expect(attempted, isEmpty);
    expect(platform.closeCalls, 1);

    await tester.enterText(_field, '🫹');
    await _waitForEmoji(tester);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await sendCtrlShortcut(tester, LogicalKeyboardKey.enter);
    expect(attempted, ['🫹🏻']);
    expect(recents.ids, ['U+1FAF9 U+1F3FB', 'U+1F469 U+200D U+1F4BB']);
    // A failed paste keeps the launcher open with the manual paste hint.
    expect(platform.closeCalls, 1);
    expect(find.text('Copied. Paste it in the target window.'), findsOneWidget);
  });

  testWidgets('Symbols have their own results and preserve bare code points', (
    tester,
  ) async {
    final clipboard = StubClipboardClient();
    final attempted = <String>[];
    final platform = FakeClipboardPlatform(
      canPasteToPrevious: true,
      onPaste: () => attempted.add(clipboard.publishedTexts.last),
    );
    final recents = _Recents();
    await _render(
      tester,
      () async => catalog,
      client: clipboard,
      platform: platform,
      preferences: const EmojiPreferences(recents: true),
      recents: recents,
    );
    await tester.enterText(_field, ':©');
    await _waitForEmoji(tester);
    expect(
      tester
          .widget<EmojiResults>(find.byType(EmojiResults))
          .results
          .map((result) => result.emoji),
      ['©️', '©'],
    );
    await tester.tap(find.text('Symbols'));
    await _waitForEmoji(tester);
    final results = tester.widget<EmojiResults>(find.byType(EmojiResults));
    expect(results.results.single.kind, EmojiResultKind.symbol);
    expect(results.results.single.emoji, '©');
    await sendCtrlShortcut(tester, LogicalKeyboardKey.enter, settle: false);
    await tester.pump();
    expect(clipboard.publishedTexts, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clipboard.publishedTexts, ['©']);
    expect(attempted, isEmpty);
    expect(platform.closeCalls, 1);
    expect(recents.ids, ['U+1F469 U+200D U+1F4BB']);
  });

  testWidgets('Symbols still appear when the Emoji catalog fails to load', (
    tester,
  ) async {
    await _render(tester, () async => throw const FormatException('broken'));
    await tester.enterText(_field, ':arrow right double');
    await _waitForEmoji(tester);
    final results = tester.widget<EmojiResults>(find.byType(EmojiResults));
    expect(results.results.first.emoji, '⇒');
    expect(
      results.results.every((result) => result.kind == EmojiResultKind.symbol),
      isTrue,
    );
  });
}
