import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/calculator/calculator_type.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';
import 'package:remya_launcher/features/launcher/launcher_filters.dart';

import 'helpers/launcher_test_helpers.dart';

const _math = {
  'id': 'math',
  'kind': 'math',
  'normalized': '2025 - 1 - 1 + 5',
  'interpretation': '2025 - 1 - 1 + 5',
  'value': {'tag': 'integer', 'display': '2028'},
  'formats': [
    {'id': 'dec', 'label': '2028', 'copyText': '2028'},
  ],
};
const _date = {
  'id': 'date',
  'kind': 'date',
  'normalized': '2025-01-01 + 5 days',
  'interpretation': '2025-01-01 + 5 days',
  'assumptions': ['5 read as days'],
  'value': {'tag': 'date', 'display': '2025-01-06', 'weekday': 'Mon'},
  'formats': [
    {'id': 'iso', 'label': '2025-01-06', 'copyText': '2025-01-06'},
    {'id': 'long', 'label': 'Mon, Jan 6, 2025', 'copyText': 'Mon, Jan 6, 2025'},
  ],
};
const _history = [
  {'historyId': 'h1', 'query': '1+1', 'candidate': _math},
  {'historyId': 'h2', 'query': 'date:2025-1-1+5', 'candidate': _date},
];

/// Answers `2025-1-1+5` the way the sidecar does for each mode.
FakeCalculatorClient _client({List<Object?> history = const []}) =>
    FakeCalculatorClient((op, fields) async {
      if (op == 'historyList') return calculatorEnvelope({'entries': history});
      if (op != 'preview') return calculatorEnvelope(const {});
      final revision = fields['revision'] as int?;
      return switch (fields['mode']) {
        'date' when fields['query'] == '1 m' => calculatorEnvelope({
          'status': 'invalid',
          'diagnostics': [
            {
              'code': 'type_mismatch',
              'severity': 'error',
              'parameters': {'type': 'date'},
            },
          ],
        }, revision: revision),
        'date' => calculatorEnvelope({
          'status': 'ready',
          'candidates': [_date],
        }, revision: revision),
        _ => calculatorEnvelope({
          'status': 'needs_disambiguation',
          'primaryCandidateId': 'math',
          'candidates': [_math, _date],
        }, revision: revision),
      };
    });

void main() {
  test('a typed prefix names a type by any start of its name', () {
    expect(CalculatorType.split('d:2025-1-1+5'), (
      CalculatorType.date,
      '2025-1-1+5',
    ));
    expect(CalculatorType.split('Bits: 255'), (CalculatorType.bits, '255'));
    expect(CalculatorType.split('a:'), (CalculatorType.auto, ''));
    for (final query in ['9:00', 'x:1', '2025-01-01 10:00', 'dates:1', ':']) {
      expect(CalculatorType.split(query), isNull, reason: query);
    }
  });

  Future<(FakeCalculatorClient, Finder)> pump(
    WidgetTester tester, {
    List<Object?> history = const [],
  }) async {
    final client = _client(history: history);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClipboardLauncher(
            client: StubClipboardClient(),
            platform: FakeClipboardPlatform(),
            calculatorClient: client,
          ),
        ),
      ),
    );
    return (client, find.byType(TextFormField));
  }

  String textOf(WidgetTester tester, Finder field) =>
      tester.widget<TextFormField>(field).controller!.text;

  Object? lastMode(FakeCalculatorClient client) =>
      client.calls.lastWhere((call) => call.$1 == 'preview').$2['mode'];

  Finder chip(String label, {bool detected = false}) => find.descendant(
    of: find.descendant(
      of: find.byType(LauncherFilters),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (detected
                ? widget.properties.hint == 'Detected'
                : widget.properties.selected == true),
      ),
    ),
    matching: find.text(label, findRichText: true),
  );

  testWidgets('=d: pins a type from All and Ctrl+F cycles it', (tester) async {
    final (client, field) = await pump(tester);
    await tester.enterText(field, '=d:2025-1-1+5');
    await tester.pumpAndSettle();
    expect(textOf(tester, field), '2025-1-1+5');
    expect(lastMode(client), 'date');
    expect(chip('Date'), findsOneWidget);
    expect(find.text('2025-01-06 Mon', findRichText: true), findsOneWidget);
    expect(find.text('5 read as days'), findsOneWidget);

    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyF);
    expect(lastMode(client), 'bits');
    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyF);
    expect(lastMode(client), isNull);
    expect(textOf(tester, field), '2025-1-1+5');
  });

  testWidgets('Auto marks the type of the selected reading', (tester) async {
    final (_, field) = await pump(tester);
    await tester.enterText(field, '2025-1-1+5');
    await tester.pumpAndSettle();
    expect(find.text('2 readings'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(chip('Auto'), findsOneWidget);
    expect(chip('Math', detected: true), findsOneWidget);

    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyI);
    expect(chip('Auto'), findsOneWidget);
    expect(chip('Date', detected: true), findsOneWidget);
  });

  testWidgets('an empty pinned type filters history and returns to Auto', (
    tester,
  ) async {
    final (_, field) = await pump(tester, history: _history);
    await tester.enterText(field, '=d:');
    await tester.pumpAndSettle();
    expect(find.text('date:2025-1-1+5', findRichText: true), findsOneWidget);
    expect(find.text('1+1', findRichText: true), findsNothing);
    expect(find.text('back to Auto'), findsOneWidget);

    // History first, then the examples.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(textOf(tester, field), CalculatorType.date.examples.first.query);

    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(chip('Auto'), findsOneWidget);
    expect(find.text('1+1', findRichText: true), findsOneWidget);
    expect(find.text('EXAMPLES'), findsNothing);

    // Recalling a pinned calculation restores its type.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(textOf(tester, field), '2025-1-1+5');
    expect(chip('Date'), findsOneWidget);

    // Escape clears the text, then the type, then leaves Calc.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(textOf(tester, field), '');
    expect(chip('Date'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(chip('Auto'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Currency'), findsNothing);
  });

  testWidgets('first use offers one example per type', (tester) async {
    final (_, field) = await pump(tester);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit5);
    await tester.pumpAndSettle();
    for (final example in CalculatorType.overview) {
      expect(find.text(example.query, findRichText: true), findsOneWidget);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(textOf(tester, field), CalculatorType.math.sample);
  });

  testWidgets('a pinned type that cannot read the input says so', (
    tester,
  ) async {
    final (_, field) = await pump(tester);
    await tester.enterText(field, '=date:1 m');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text("Can't read this as a date"), findsOneWidget);
    expect(find.text('Change type'), findsOneWidget);
    expect(chip('Date'), findsOneWidget);
  });
}
