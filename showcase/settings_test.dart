import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/clipboard/clipboard_settings.dart';

import 'samples.dart';
import 'support.dart';

void main() {
  testWidgets('settings window clipboard page', (tester) async {
    await loadLauncherShowcaseAssets(tester);
    await captureAdaptive(
      tester,
      'settings-clipboard',
      const Size(980, 620),
      (brightness) => launcherSettingsApp(
        brightness: brightness,
        child: ClipboardSettingsWindow(
          initialPage: 'clipboard',
          client: ShowcaseSettingsClient(),
          clipboard: const ShowcaseClipboardClient(),
          apps: ShowcaseAppsClient(),
          web: ShowcaseWebClient(),
          files: ShowcaseFilesClient(),
        ),
      ),
      verify: (tester, _) async {
        expect(find.text('Clipboard history'), findsOneWidget);
        expect(find.text('200 items'), findsOneWidget);
        expect(find.text('30 days'), findsOneWidget);
        expect(find.text('Unavailable'), findsNothing);
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
}
