import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:remya_ui/testing.dart';

void main() {
  test('every supported language has valid translations', () {
    expect(translationProblems(Directory('lib/l10n')), isEmpty);
  });
}
