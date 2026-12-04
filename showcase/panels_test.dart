import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/launcher/launcher_panel.dart';
import 'package:remya_launcher/features/preview/launcher_examples.dart';

import 'samples.dart';
import 'support.dart';

const _linux = TargetPlatformVariant({TargetPlatform.linux});

void main() {
  testWidgets('unified search panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-all',
      const Size(840, 620),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(example: .results),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('Visual Studio Code'), findsOneWidget);
        expect(find.text('WEB HISTORY'), findsOneWidget);
        _expectInsidePanel(tester, find.text('Actions'));
        _expectInsidePanel(tester, find.text('Complete'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('files panel with preview', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-files',
      const Size(930, 740),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(example: .files),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('launcher-spec.md'), findsOneWidget);
        expect(find.text('ALSO MATCHING (SAMPLE)'), findsOneWidget);
        _expectInsidePanel(tester, find.text('Preview'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('clipboard history panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-clipboard',
      const Size(1010, 830),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(
          example: .clipboard,
          clipboardType: 'command',
        ),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('PINNED'), findsOneWidget);
        expect(find.text('pnpm add -D @types/node'), findsWidgets);
        _expectInsidePanel(tester, find.text('YESTERDAY'));
        _expectInsidePanel(tester, find.text('Reveal hidden'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('calculator panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-calculator',
      const Size(840, 620),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(example: .calculator),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.textContaining('3,758.10'), findsOneWidget);
        expect(find.text('HISTORY'), findsOneWidget);
        _expectInsidePanel(tester, find.text('(42 − 7) × 1.08  =  37.8'));
        _expectInsidePanel(tester, find.text('Leave Calc'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('web panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-web',
      const Size(840, 520),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(example: .web),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('HISTORY'), findsOneWidget);
        expect(find.text('SEARCH'), findsOneWidget);
        _expectInsidePanel(tester, find.text('Forget'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('characters panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-characters',
      const Size(840, 560),
      (brightness) =>
          launcherPanelApp(brightness: brightness, child: charactersPanel()),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('right arrow'), findsOneWidget);
        expect(find.text('rightwards double arrow'), findsOneWidget);
        _expectInsidePanel(tester, find.text('Back'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);

  testWidgets('actions menu panel', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'launcher-actions',
      const Size(930, 740),
      (brightness) => launcherPanelApp(
        brightness: brightness,
        child: const LauncherExampleView(example: .actions),
      ),
      verify: (tester, _) async {
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text('Open terminal here'), findsOneWidget);
        expect(find.text('Move to trash'), findsOneWidget);
        _expectInsidePanel(tester, find.text('Back to results'));
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _linux);
}

void _expectInsidePanel(WidgetTester tester, Finder lastElement) {
  final panel = tester.getRect(find.byType(LauncherPanel));
  final item = tester.getRect(lastElement.last);
  expect(item.bottom, lessThanOrEqualTo(panel.bottom));
  expect(item.right, lessThanOrEqualTo(panel.right));
}
