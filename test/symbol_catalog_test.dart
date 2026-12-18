import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remya_launcher/features/emoji/emoji_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EmojiCatalog symbols;
  setUpAll(() async => symbols = await EmojiCatalog.loadSymbols());

  test('finds symbols by name, alias, words, character and code point', () {
    const cases = [
      ('copyright', 'en', '©'),
      ('trademark', 'en', '™'),
      ('right   arrow', 'en', '→'),
      ('arrow right double', 'en', '⇒'),
      ('summation n-ary', 'en', '∑'),
      ('infinity', 'en', '∞'),
      ('＋／－', 'en', '±'),
      ('alpha', 'en', 'α'),
      ('half', 'en', '½'),
      ('command key', 'en', '⌘'),
      ('checkmark', 'en', '✓'),
      ('baht', 'en', '฿'),
      ('省略號', 'zh-Hant', '…'),
      ('向右的箭头', 'zh-Hans', '→'),
      ('ユーロ', 'ja', '€'),
      ('u+a9', 'en', '©'),
      ('0x2122', 'en', '™'),
      ('2192', 'en', '→'),
      ('…', 'en', '…'),
      ('in', 'en', '∈'),
      ('belong to', 'en', '∈'),
      (r'\in', 'en', '∈'),
      ('not in', 'en', '∉'),
      ('gradient', 'en', '∇'),
      ('forall', 'en', '∀'),
      (r'\rightarrow', 'en', '→'),
      ('!=', 'en', '≠'),
      ('->', 'en', '→'),
      ('属于', 'zh-Hans', '∈'),
      ('屬於', 'zh-Hant', '∈'),
      ('梯度', 'zh-Hans', '∇'),
    ];
    for (final (query, locale, expected) in cases) {
      final result = symbols.search(query, locale: locale).first;
      expect(result.emoji, expected, reason: query);
      expect(result.kind, EmojiResultKind.symbol);
    }
    expect(symbols.search('right arrow').first.matchedTerm, 'right arrow');
    expect(symbols.search('U+2211').single.codePoints, 'U+2211');
    expect(symbols.search('box drawings light', limit: 20), hasLength(20));
    expect(symbols.search('→', locale: 'zh-Hans').single.name, '向右的箭头');
  });

  test('supports browsing, limits and invalid input', () {
    expect(symbols.browse().length, greaterThanOrEqualTo(1000));
    expect(
      symbols.search('   ', limit: 3).map((item) => item.emoji),
      symbols.browse().take(3).map((item) => item.emoji),
    );
    expect(symbols.search('x' * 257), isEmpty);
    expect(symbols.search('', limit: 0), isEmpty);
    expect(symbols.search('U+D800'), isEmpty);
    expect(symbols.search('U+110000'), isEmpty);
    expect(symbols.search('👩‍💻'), isEmpty);
    expect(symbols.search('©️'), isEmpty);
  });

  test(
    'keeps every symbol distinct and separate from fully qualified Emoji',
    () async {
      final entries = symbols.browse();
      final characters = {for (final entry in entries) entry.emoji};
      final catalog = jsonDecode(
        await rootBundle.loadString('assets/emoji/catalog.json'),
      ) as Map<String, dynamic>;
      final emoji = {
        for (final row in (catalog['common'] as List).cast<String>())
          row.split('|').first,
      };
      expect(characters, hasLength(entries.length));
      expect(characters.intersection(emoji), isEmpty);
      for (final symbol in entries) {
        expect(symbol.kind, EmojiResultKind.symbol);
        expect(symbols.search(symbol.emoji).single.emoji, symbol.emoji);
        expect(symbols.search(symbol.codePoints).single.emoji, symbol.emoji);
      }
    },
  );
}
