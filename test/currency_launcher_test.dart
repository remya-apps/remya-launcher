import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/calculator/calculator_results.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';
import 'package:remya_launcher/features/emoji/emoji_settings.dart';

import 'helpers/launcher_test_helpers.dart';

Map<String, Object?> _conversion({required bool stale, int? revision}) =>
    calculatorEnvelope({
      'status': 'ready',
      'candidates': [
        {
          'id': 'fx',
          'kind': 'currency',
          'normalized': '100 USD to CNY',
          'value': {
            'tag': 'currency',
            'source': 'USD',
            'target': 'CNY',
            'sourceAmount': '100',
            'display': 'approx. ¥670.38',
            'rateDecimal': '6.7037634408602150537634408602',
            'effectiveDate': stale ? '2026-12-12' : '2026-12-18',
          },
          'formats': [
            {'id': 'primary', 'label': 'approx. ¥670.38', 'copyText': '670.38'},
          ],
          'diagnostics': [
            if (stale)
              {
                'code': 'rate_stale',
                'severity': 'warning',
                'parameters': {'freshness': 'stale_usable'},
              },
          ],
        },
      ],
    }, revision: revision);

Map<String, Object?> _unavailable(String reason, int? revision) =>
    calculatorEnvelope({
      'status': 'error',
      'diagnostics': [
        {
          'code': 'rate_unavailable',
          'severity': 'error',
          'parameters': {'reason': reason},
        },
      ],
    }, revision: revision);

Future<void> _pump(WidgetTester tester, FakeCalculatorClient client) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClipboardLauncher(
            client: StubClipboardClient(),
            platform: FakeClipboardPlatform(),
            calculatorClient: client,
            loadEmojiPreferences: () async => const EmojiPreferences(),
          ),
        ),
      ),
    );

int _refreshes(FakeCalculatorClient client) =>
    client.calls.where((call) => call.$1 == 'fxRefresh').length;

void main() {
  final field = find.byType(TextFormField);

  test('flags follow the currency code, except TWD and shared currencies', () {
    expect(currencyFlag('USD'), '🇺🇸');
    expect(currencyFlag('EUR'), '🇪🇺');
    expect(currencyFlag('TWD'), isNull);
    expect(currencyFlag('XAU'), isNull);
    expect(currencyFlag(''), isNull);
  });

  testWidgets('stale rates refresh once and the result updates in place', (
    tester,
  ) async {
    final refresh = Completer<Map<String, Object?>>();
    var stale = true;
    final client = FakeCalculatorClient((op, fields) async {
      if (op == 'fxRefresh') return refresh.future;
      if (op != 'preview') return calculatorEnvelope({'entries': const []});
      return _conversion(stale: stale, revision: fields['revision'] as int?);
    });
    await _pump(tester, client);
    await tester.enterText(field, '=100 usd to cny');
    await tester.pumpAndSettle();

    expect(find.text('🇺🇸 100 USD → 🇨🇳 CNY'), findsOneWidget);
    expect(find.text('¥670.38  approx.', findRichText: true), findsOneWidget);
    expect(find.text('1 USD = 6.70376 CNY'), findsOneWidget);
    expect(
      find.text('ECB rate from Dec 12, 2026. Updating rates…'),
      findsOneWidget,
    );

    stale = false;
    refresh.complete(calculatorEnvelope(const {}));
    await tester.pumpAndSettle();
    expect(find.text('ECB rate from Dec 18, 2026'), findsOneWidget);
    expect(_refreshes(client), 1);
  });

  testWidgets('a failed refresh keeps the old rate and is not repeated', (
    tester,
  ) async {
    final client = FakeCalculatorClient((op, fields) async {
      if (op == 'fxRefresh') return calculatorEnvelope(const {}, ok: false);
      if (op != 'preview') return calculatorEnvelope({'entries': const []});
      return _conversion(stale: true, revision: fields['revision'] as int?);
    });
    await _pump(tester, client);
    await tester.enterText(field, '=100 usd to cny');
    await tester.pumpAndSettle();
    expect(
      find.text("Couldn't update. Using rates from Dec 12, 2026"),
      findsOneWidget,
    );
    await tester.enterText(field, '200 usd to cny');
    await tester.pumpAndSettle();
    expect(_refreshes(client), 1);

    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();
    expect(_refreshes(client), 2);
  });

  testWidgets('missing rates load from All without showing an error first', (
    tester,
  ) async {
    final refresh = Completer<Map<String, Object?>>();
    final client = FakeCalculatorClient((op, fields) async {
      if (op == 'fxRefresh') return refresh.future;
      if (op != 'preview') return calculatorEnvelope({'entries': const []});
      final revision = fields['revision'] as int?;
      return refresh.isCompleted
          ? _conversion(stale: false, revision: revision)
          : _unavailable('missing_snapshot', revision);
    });
    await _pump(tester, client);
    await tester.enterText(field, '100 usd to cny');
    await tester.pumpAndSettle();
    expect(_refreshes(client), 1);

    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit5, settle: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Updating rates…'), findsOneWidget);
    expect(find.text('Refresh rates'), findsNothing);

    refresh.complete(calculatorEnvelope(const {}));
    await tester.pumpAndSettle();
    expect(find.text('¥670.38  approx.', findRichText: true), findsOneWidget);
  });

  testWidgets('an unsupported currency does not trigger a refresh', (
    tester,
  ) async {
    final client = FakeCalculatorClient(
      (op, fields) async => op == 'preview'
          ? _unavailable('unsupported_currency', fields['revision'] as int?)
          : calculatorEnvelope({'entries': const []}),
    );
    await _pump(tester, client);
    await tester.enterText(field, '=100 usd to abc');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(_refreshes(client), 0);
  });

  testWidgets('switching scopes keeps the query and its cursor', (
    tester,
  ) async {
    final client = FakeCalculatorClient(
      (op, fields) async => calculatorEnvelope({'entries': const []}),
    );
    await _pump(tester, client);
    await tester.enterText(field, 'arrow');
    final text = tester.widget<TextFormField>(field).controller!
      ..selection = const TextSelection.collapsed(offset: 2);
    for (final key in [
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit1,
    ]) {
      await sendCtrlShortcut(tester, key, settle: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(text.text, 'arrow', reason: key.debugName);
      expect(text.selection.baseOffset, 2, reason: key.debugName);
    }
  });

  testWidgets('a scope prefix does not stay in the field', (tester) async {
    final client = FakeCalculatorClient(
      (op, fields) async => calculatorEnvelope({'entries': const []}),
    );
    for (final prefix in [';', '>']) {
      await _pump(tester, client);
      await tester.enterText(field, prefix);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<TextFormField>(field).controller!.text, '');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
