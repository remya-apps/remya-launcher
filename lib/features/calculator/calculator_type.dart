import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';

typedef CalculatorExample = ({
  String query,
  String description,
  LauncherIconName icon,
});

/// Calculation types the user can pin. [auto] lets the backend decide.
enum CalculatorType {
  auto,
  math(icon: .calculate, sample: '(42 - 7) * 1.08', kinds: {'math'}),
  units(
    icon: .straighten,
    sample: '100 Mbps to MB/s',
    kinds: {'unit_conversion', 'chemistry_conversion'},
  ),
  currency(icon: .money, sample: '100 usd to eur', kinds: {'currency'}),
  date(
    icon: .event,
    sample: 'today + 2 weeks',
    kinds: {'date', 'time_conversion'},
  ),
  bits(
    icon: .memory,
    sample: '0xff & 12',
    kinds: {'programmer', 'float_format'},
  );

  const CalculatorType({this.icon, this.sample = '', this.kinds = const {}});

  /// Null for [auto], which is not a type of its own.
  final LauncherIconName? icon;
  final String sample;

  /// Backend candidate kinds that belong to this type.
  final Set<String> kinds;

  String get label => switch (this) {
    .auto => l10n.auto,
    .math => l10n.math,
    .units => l10n.units,
    .currency => l10n.currency,
    .date => l10n.date,
    .bits => l10n.bits,
  };

  String get summary => switch (this) {
    .auto => '',
    .math => l10n.arithmeticFunctionsVariables,
    .units => l10n.measurementsAndChemicalAmounts,
    .currency => l10n.dailyReferenceRates,
    .date => l10n.addSubtractCompareTimeZones,
    .bits => l10n.numberBasesBitwiseFloatFormats,
  };

  /// Says that the input does not fit this type.
  String get misread => switch (this) {
    .auto => l10n.cantReadThisAsTheSelectedType,
    .math => l10n.misreadMath,
    .units => l10n.misreadUnits,
    .currency => l10n.misreadCurrency,
    .date => l10n.misreadDate,
    .bits => l10n.misreadBits,
  };

  List<CalculatorExample> get examples => switch (this) {
    .auto => const [],
    .math => [
      (
        query: '(42 - 7) * 1.08',
        description: l10n.arithmeticWithParentheses,
        icon: .calculate,
      ),
      (
        query: 'sqrt(2) * 3^2',
        description: l10n.functionsAndPowers,
        icon: .functions,
      ),
      (query: '2 * pi * 6', description: l10n.constants, icon: .pi),
    ],
    .units => [
      (
        query: '100 Mbps to MB/s',
        description: l10n.dataRatesAndSizes,
        icon: .straighten,
      ),
      (
        query: '100 km/h to mph',
        description: l10n.everydayMeasurements,
        icon: .straighten,
      ),
      (
        query: '2 mmol to mg using NaCl',
        description: l10n.chemicalAmounts,
        icon: .straighten,
      ),
    ],
    .currency => [
      (query: '100 usd to eur', description: l10n.currencyCodes, icon: .money),
      (query: '¥2999 in usd', description: l10n.currencySymbols, icon: .money),
    ],
    .date => [
      (
        query: 'today + 2 weeks 3 days',
        description: l10n.addOrSubtractDWMoY,
        icon: .event,
      ),
      (
        query: 'today - (2025-01-01 + 1 week)',
        description: l10n.daysBetweenTwoDates,
        icon: .event,
      ),
      (
        query: '3 weeks after Mar 20 2026',
        description: l10n.sayItAgoFromNowSinceUntil,
        icon: .event,
      ),
      (
        query: '3pm PST in beijing',
        description: l10n.convertBetweenTimeZones,
        icon: .schedule,
      ),
    ],
    .bits => [
      (query: '255', description: l10n.hexDecimalOctalAndBinary, icon: .memory),
      (query: '0xff & 12', description: l10n.bitwiseOperations, icon: .memory),
      (query: '1.5', description: l10n.storedAsFp32Fp16AndBf16, icon: .memory),
    ],
  };

  String get placeholder => this == auto
      ? l10n.expressionConversionOrSearchFunctionsUnits
      : l10n.calculatorPlaceholder(type: label, example: sample);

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
