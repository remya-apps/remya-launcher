import '../launcher/launcher_controls.dart';

typedef CalculatorExample = ({
  String query,
  String description,
  LauncherIconName icon,
});

/// Calculation types the user can pin. [auto] lets the backend decide.
enum CalculatorType {
  auto('Auto'),
  math(
    'Math',
    icon: .calculate,
    noun: 'math',
    summary: 'arithmetic, functions, variables',
    sample: '(42 - 7) * 1.08',
    kinds: {'math'},
    examples: [
      (
        query: '(42 - 7) * 1.08',
        description: 'Arithmetic with parentheses',
        icon: .calculate,
      ),
      (
        query: 'sqrt(2) * 3^2',
        description: 'Functions and powers',
        icon: .functions,
      ),
      (query: '2 * pi * 6', description: 'Constants', icon: .pi),
    ],
  ),
  units(
    'Units',
    icon: .straighten,
    noun: 'a unit conversion',
    summary: 'measurements and chemical amounts',
    sample: '100 Mbps to MB/s',
    kinds: {'unit_conversion', 'chemistry_conversion'},
    examples: [
      (
        query: '100 Mbps to MB/s',
        description: 'Data rates and sizes',
        icon: .straighten,
      ),
      (
        query: '100 km/h to mph',
        description: 'Everyday measurements',
        icon: .straighten,
      ),
      (
        query: '2 mmol to mg using NaCl',
        description: 'Chemical amounts',
        icon: .straighten,
      ),
    ],
  ),
  currency(
    'Currency',
    icon: .money,
    noun: 'a currency conversion',
    summary: 'daily reference rates',
    sample: '100 usd to eur',
    kinds: {'currency'},
    examples: [
      (query: '100 usd to eur', description: 'Currency codes', icon: .money),
      (query: '¥2999 in usd', description: 'Currency symbols', icon: .money),
    ],
  ),
  date(
    'Date',
    icon: .event,
    noun: 'a date',
    summary: 'add, subtract, compare, time zones',
    sample: 'today + 2 weeks',
    kinds: {'date', 'time_conversion'},
    examples: [
      (
        query: 'today + 2 weeks 3 days',
        description: 'Add or subtract d, w, mo, y, h, min',
        icon: .event,
      ),
      (
        query: 'today - (2025-01-01 + 1 week)',
        description: 'Days between two dates',
        icon: .event,
      ),
      (
        query: '3 weeks after Mar 20 2026',
        description: 'Say it: ago, from now, since, until, next friday',
        icon: .event,
      ),
      (
        query: '3pm PST in beijing',
        description: 'Convert between time zones',
        icon: .schedule,
      ),
    ],
  ),
  bits(
    'Bits',
    icon: .memory,
    noun: 'bits',
    summary: 'number bases, bitwise, float formats',
    sample: '0xff & 12',
    kinds: {'programmer', 'float_format'},
    examples: [
      (
        query: '255',
        description: 'Hex, decimal, octal and binary',
        icon: .memory,
      ),
      (query: '0xff & 12', description: 'Bitwise operations', icon: .memory),
      (
        query: '1.5',
        description: 'Stored as fp32, fp16 and bf16',
        icon: .memory,
      ),
    ],
  );

  const CalculatorType(
    this.label, {
    this.icon,
    this.noun = '',
    this.summary = '',
    this.sample = '',
    this.kinds = const {},
    this.examples = const [],
  });

  final String label;

  /// Null for [auto], which is not a type of its own.
  final LauncherIconName? icon;
  final String noun;
  final String summary;
  final String sample;

  /// Backend candidate kinds that belong to this type.
  final Set<String> kinds;
  final List<CalculatorExample> examples;

  String get placeholder => this == auto
      ? 'Expression, conversion, or search functions & units'
      : '$label, e.g. $sample';

  static CalculatorType? forKind(String? kind) =>
      values.where((type) => type.kinds.contains(kind)).firstOrNull;

  static CalculatorType? byName(Object? name) =>
      values.where((type) => type.name == name).firstOrNull;

  /// One example per type, shown before there is any history.
  static List<CalculatorExample> get overview => [
    for (final type in values.skip(1))
      (
        query: type.sample,
        description: '${type.label}: ${type.summary}',
        icon: type.icon!,
      ),
  ];

  static final _prefix = RegExp(r'^\s*([a-zA-Z]+):\s*');

  /// Splits a typed `date:` prefix off [query]. The start of a name is enough.
  static (CalculatorType, String)? split(String query) {
    final match = _prefix.firstMatch(query);
    if (match == null) return null;
    final name = match[1]!.toLowerCase();
    final type = values.where((type) => type.name.startsWith(name)).firstOrNull;
    return type == null ? null : (type, query.substring(match.end));
  }
}
