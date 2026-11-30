import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/app.dart';
import 'package:remya_launcher/features/launcher/launcher_panel.dart';
import 'package:remya_launcher/features/preview/launcher_examples.dart';

void main() {
  for (final (example, filename, label) in [
    (LauncherExample.results, 'search.png', 'WEB HISTORY'),
    (LauncherExample.files, 'files.png', 'ALSO MATCHING (SAMPLE)'),
  ]) {
    testWidgets('renders the ${example.name} preview', (tester) async {
      await tester.runAsync(_loadFonts);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(920, example == .files ? 760 : 630);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final oldShadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('showcase'),
            child: RemyaLauncherApp(example: example),
          ),
        );
        await tester.runAsync(() async {
          for (final element in find.byType(Image).evaluate()) {
            await precacheImage((element.widget as Image).image, element);
          }
        });
        await tester.pumpAndSettle();
        expect(find.byType(LauncherPanel), findsOneWidget);
        expect(find.text(label), findsOneWidget);
        await expectLater(
          find.byKey(const ValueKey('showcase')),
          matchesGoldenFile(filename),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        debugDisableShadows = oldShadows;
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
  }
}

Future<void> _loadFonts() async {
  final inter = Process.runSync('env', [
    '-u',
    'FONTCONFIG_FILE',
    'fc-match',
    '--format=%{family}\n%{file}',
    'Inter',
  ]);
  final [family, path] = (inter.stdout as String).split('\n');
  expect(family.split(','), contains('Inter'));
  final data = ByteData.sublistView(await File(path).readAsBytes());
  await (FontLoader('Inter')..addFont(Future.value(data))).load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}
