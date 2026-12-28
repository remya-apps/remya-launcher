import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remya_launcher/l10n/generated/app_localizations_ru.dart';
import 'package:remya_launcher/l10n/generated/app_localizations_uk.dart';
import 'package:remya_ui/testing.dart';

void main() {
  test('every supported language has valid translations', () {
    expect(translationProblems(Directory('lib/l10n')), isEmpty);
  });

  test(
    'clipboard limits show the correct maximum in Russian and Ukrainian',
    () {
      for (final messages in [AppLocalizationsRu(), AppLocalizationsUk()]) {
        for (final prompt in [messages.enterItems, messages.enterDays]) {
          expect(prompt(count: 1), startsWith('Максимум 1 '));
          expect(prompt(count: 21), startsWith('Максимум 21 '));
          for (final count in [2, 5, 365, 5000]) {
            expect(prompt(count: count), contains(' 1 до $count '));
          }
        }
      }
    },
  );
}
