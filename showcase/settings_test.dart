import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/clipboard/clipboard_settings.dart';

import 'samples.dart';
import 'support.dart';

void main() {
  for (final page in ['clipboard', 'shortcuts']) {
    testWidgets('settings window $page page', (tester) async {
      await loadLauncherShowcaseAssets(tester);
      await captureAdaptive(
        tester,
        'settings-$page',
        // Native width plus 16 px shadows, with room for the search field.
        const Size(792, 700),
        (brightness) => launcherSettingsApp(
          brightness: brightness,
          child: ClipboardSettingsWindow(
            initialPage: page,
            client: ShowcaseSettingsClient(),
            clipboard: const ShowcaseClipboardClient(),
            apps: ShowcaseAppsClient(),
            web: ShowcaseWebClient(),
            files: ShowcaseFilesClient(),
          ),
        ),
        verify: (tester, _) async {
          if (page == 'shortcuts') {
            expect(find.text('Global shortcuts'), findsOneWidget);
            expect(find.text('In-app shortcuts'), findsOneWidget);
            expect(find.text('Super (L)'), findsOneWidget);
            expect(find.text('Not set'), findsNothing);
            expect(
              tester.getBottomLeft(find.byType(SearchBar)).dy,
              lessThan(
                tester.getBottomLeft(find.byType(ClipboardSettingsWindow)).dy,
              ),
            );
          } else {
            expect(find.text('Clipboard history'), findsOneWidget);
            expect(find.text('200 items'), findsOneWidget);
            expect(find.text('30 days'), findsOneWidget);
          }
          expect(find.text('Unavailable'), findsNothing);
        },
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
  }
}
