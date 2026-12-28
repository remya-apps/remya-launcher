import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../launcher/launcher_controls.dart';
import '../launcher/launcher_details.dart';
import '../launcher/launcher_filters.dart';
import '../launcher/launcher_results.dart';
import '../shortcuts/launcher_shortcuts.dart';
import 'calculator_controller.dart';
import 'calculator_type.dart';

/// Main calculator result, discovery, history, and error view for `Calc` scope.
class CalculatorResults extends StatelessWidget {
  const CalculatorResults({
    required this.controller,
    required this.compact,
    required this.onCopyResult,
    required this.onCopyText,
    required this.onApplyEdit,
    required this.onFillQuery,
    required this.onActions,
    this.onClearHistory,
    this.shortcuts = const LauncherShortcuts.defaults(),
    super.key,
  });

  final CalculatorController controller;
  final bool compact;
  final VoidCallback onCopyResult;
  final ValueChanged<String> onCopyText;
  final ValueChanged<CalculatorTextEdit> onApplyEdit;
  final ValueChanged<String> onFillQuery;
  final VoidCallback onActions;
  final VoidCallback? onClearHistory;
  final LauncherShortcuts shortcuts;

  @override
  Widget build(BuildContext context) {
    final filterKeys = shortcuts.keycapsOf(.cycleFilter);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 6,
      children: [
        LauncherFilters(
          counts: {for (final type in CalculatorType.values) type.label: null},
          icons: {
            for (final type in CalculatorType.values) type.label: ?type.icon,
          },
          selected: controller.type.label,
          detected: controller.detectedType?.label,
          shortcut: filterKeys.isEmpty ? null : RemyaKeyHint(filterKeys),
          onSelected: (label) => controller.setType(
            CalculatorType.values.firstWhere((type) => type.label == label),
          ),
        ),
        _content(),
      ],
    );
  }

  Widget _content() {
    if (controller.backendError case final error?) {
      return _UnavailableBanner(message: error, onRetry: controller.retry);
    }

    if (controller.query.trim().isEmpty) {
      return _HistoryView(
        controller: controller,
        compact: compact,
        onCopy: onCopyText,
        onEdit: onFillQuery,
        onClearHistory: onClearHistory,
        onActions: onActions,
      );
    }

    final candidate = controller.selectedCandidate;
    final correctionEdit = controller.pendingCorrectionEdit;
    final showError = controller.shouldShowError;
    final completions = controller.completions;
    final catalog = controller.catalogEntries;
    final refreshRates = controller.hasRateDiagnostic
        ? controller.refreshRates
        : null;

    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        if (controller.awaitingRates) ...[
          LinearProgressIndicator(semanticsLabel: l10n.updatingRates),
          _EmptyHint(l10n.updatingRates2),
        ] else if (controller.loadingPreview && candidate == null && !showError)
          LinearProgressIndicator(semanticsLabel: l10n.evaluatingQuery),
        if (showError)
          _ErrorPanel(
            diagnostics: controller.errorDiagnostics,
            selectedIndex: controller.selectedSuggestionIndex,
            refreshingRates: controller.refreshingRates,
            rateRefreshFailed: controller.rateRefreshFailed,
            onRefreshRates: refreshRates,
            onSuggestionSelected: (suggestion) {
              if (suggestion.replacement case final edit?) {
                onApplyEdit(edit);
              } else {
                onFillQuery(suggestion.label);
              }
            },
          ),
        // A bit-width overflow must not hide the control that fixes it.
        if (showError &&
            controller.errorDiagnostics.firstOrNull?.parameters['bitWidth'] !=
                null)
          _ProgrammerBar(controller: controller, shortcuts: shortcuts),
        if (!showError &&
            candidate != null &&
            candidate.kind != 'catalog_search') ...[
          GestureDetector(
            onSecondaryTap: onActions,
            child: _HeroSection(
              candidate: candidate,
              controller: controller,
              shortcuts: shortcuts,
              onCopy: controller.isCopyableResult ? onCopyResult : null,
              onApplyCorrection: correctionEdit == null
                  ? null
                  : () => onApplyEdit(correctionEdit),
            ),
          ),
          if (candidate.floatValues.isNotEmpty)
            _FormatTable(
              title: l10n.allFormatsHeading,
              rows: [
                for (final id in ['fp32', 'fp16', 'bf16'])
                  for (final value in candidate.floatValues.where(
                    (v) => v.str('format') == id,
                  ))
                    (
                      id,
                      '${value.str('bitsHex')}   ${_shortDecimal(value.str('storedDecimal'))}   ${_shortDecimal(value.str('absoluteError'))}',
                    ),
              ],
              selected: controller.selectedFormatId,
              onSelect: controller.selectFormat,
            ),
          if (candidate.value?.tag == 'currency')
            _FavouriteCurrencies(candidate: candidate),
          if (candidate.value?.tag == 'time')
            _PinnedZones(
              candidate: candidate,
              onSelect: controller.selectFormat,
            ),
          if (candidate.kind == 'math')
            _ExpressionReferences(expression: candidate.normalized),
          if (controller.candidates.length == 1 &&
              correctionEdit == null &&
              (candidate.kind == 'math' || candidate.kind == 'unit_conversion'))
            _HistoryView(
              controller: controller,
              compact: compact,
              onCopy: onCopyText,
              onEdit: onFillQuery,
              relatedKind: candidate.kind,
            ),
        ],
        if (!showError && candidate == null && completions.isNotEmpty)
          _CompletionPreview(
            query: controller.query,
            completion: completions[controller.selectedCompletionIndex],
          ),
        if ((candidate == null, controller.selectedCatalogEntry?.definition)
            case (true, final definition?))
          LauncherAnswerCard(
            expression:
                '${catalog[controller.selectedCatalogIndex].symbol} (${catalog[controller.selectedCatalogIndex].name})',
            value: _groupInteger(definition.split(' ').first),
            unit: definition.contains(' ')
                ? definition.substring(definition.indexOf(' ') + 1)
                : '',
            alternatives: const [],
            onCopy: () => onCopyText(definition),
          ),
        if (!showError && controller.candidates.length > 1)
          _CandidateList(
            candidates: controller.candidates,
            selectedId: candidate?.id,
            onSelected: controller.selectCandidate,
            onActions: (id) {
              controller.selectCandidate(id);
              onActions();
            },
          ),
        if (completions.isNotEmpty)
          _CompletionList(
            completions: completions,
            selectedIndex: controller.selectedCompletionIndex,
            onApply: (completion) {
              if (completion.edit case final edit?) {
                onApplyEdit(edit);
              } else {
                onFillQuery(completion.label);
              }
            },
          ),
        if (catalog.isNotEmpty)
          _CatalogList(
            entries: catalog,
            selectedIndex: controller.selectedCatalogIndex,
            onInsert: (entry) => onFillQuery(entry.insertText),
            onActions: (index) {
              controller.moveCatalogSelection(
                index - controller.selectedCatalogIndex,
              );
              onActions();
            },
          ),
        if (!showError &&
            !controller.loadingPreview &&
            !controller.awaitingRates &&
            candidate == null &&
            completions.isEmpty &&
            catalog.isEmpty)
          _EmptyHint(
            controller.hasPendingError
                ? l10n.checkingExpression
                : l10n.noCalculatorResult,
          ),
      ],
    );
  }
}

/// Compact inline calculator group rendered inside the `All` launcher scope.
class CalculatorInlineResult extends StatelessWidget {
  const CalculatorInlineResult({
    required this.controller,
    required this.onOpenInCalc,
    required this.onCopy,
    super.key,
  });

  final CalculatorController controller;
  final VoidCallback onOpenInCalc;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final candidate = controller.selectedCandidate;
    if (candidate == null) return const SizedBox.shrink();
    final (value, approximate) = splitApproximate(
      candidate.primaryDisplay(controller.selectedFormatId),
    );
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.primaryContainer,
      borderRadius: .circular(20),
      clipBehavior: .antiAlias,
      child: InkWell(
        onTap: onOpenInCalc,
        child: Padding(
          padding: const .symmetric(horizontal: 16, vertical: 12),
          child: Row(
            spacing: 14,
            children: [
              const SizedBox.square(
                dimension: 40,
                child: LauncherSymbolTile(.calculate, selected: true),
              ),
              Expanded(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colors.onPrimaryContainer),
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Text(
                        _currencyExpression(candidate) ?? candidate.normalized,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text.rich(
                        TextSpan(
                          text: _groupInteger(value),
                          children: [
                            if (approximate)
                              LauncherApproximateMark(
                                colors.onPrimaryContainer,
                              ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 24, fontWeight: .w700),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: onCopy,
                child: RemyaKeyHint(const ['↵'], label: l10n.copy),
              ),
              if (MediaQuery.sizeOf(context).width >= 540)
                RemyaKeyHint(const ['Tab'], label: controller.openLabel),
            ],
          ),
        ),
      ),
    );
  }
}

const _approximatePrefix = 'approx. ';

/// Separates the engine's `approx. ` label, which the UI shows after the number.
(String, bool) splitApproximate(String display) =>
    display.startsWith(_approximatePrefix)
    ? (display.substring(_approximatePrefix.length), true)
    : (display, false);

TextSpan _resultSpan(BuildContext context, String display) {
  final (text, approximate) = splitApproximate(display);
  return TextSpan(
    text: text,
    children: [
      if (approximate)
        LauncherApproximateMark(Theme.of(context).colorScheme.onSurfaceVariant),
    ],
  );
}

/// Flag emoji of the area that issues [currency], drawn by the system font.
///
/// Null for TWD, which keeps the generic currency icon, and for the `X` codes
/// that belong to no single area.
@visibleForTesting
String? currencyFlag(String currency) =>
    currency.length != 3 || currency == 'TWD' || currency.startsWith('X')
    ? null
    : String.fromCharCodes([
        for (final unit in currency.substring(0, 2).codeUnits)
          0x1F1E6 + unit - 0x41,
      ]);

/// `🇺🇸 100 USD → 🇨🇳 CNY`, or null when [candidate] is not a currency.
String? _currencyExpression(CalculatorCandidate candidate) {
  final value = candidate.value;
  if (value?.tag != 'currency') return null;
  final source = value?.str('source');
  final target = value?.str('target');
  final amount = value?.str('sourceAmount');
  if (source == null || target == null || amount == null) return null;
  return [
    ?currencyFlag(source),
    amount,
    source,
    '→',
    ?currencyFlag(target),
    target,
  ].join(' ');
}

String _groupInteger(String value) => RegExp(r'^-?\d+$').hasMatch(value)
    ? value.replaceAllMapped(
        RegExp(r'\d(?=(\d{3})+$)'),
        (match) => '${match[0]},',
      )
    : value;

class _HeroSection extends StatelessWidget {
  const _HeroSection({
    required this.candidate,
    required this.controller,
    required this.shortcuts,
    this.onCopy,
    this.onApplyCorrection,
  });

  final CalculatorCandidate candidate;
  final CalculatorController controller;
  final LauncherShortcuts shortcuts;
  final VoidCallback? onCopy;
  final VoidCallback? onApplyCorrection;

  static final _quantity = RegExp(
    r'^([+-]?[\d,]+(?:\.\d+)?(?:[eE][+-]?\d+)?) (.+)$',
  );

  @override
  Widget build(BuildContext context) {
    final selected = controller.selectedFormatId;
    final chipFormats = candidate.formats
        .where((f) => !f.id.startsWith('pinned:'))
        .toList();
    final float = candidate.floatValue(selected);
    final programmer = candidate.kind == 'programmer';
    final time = candidate.value?.tag == 'time' ? candidate.value : null;
    final currency = candidate.value?.tag == 'currency';
    final date = candidate.kind == 'date';
    final pinned = selected?.startsWith('pinned:') == true;
    final display =
        float?.str('storedDecimal') ?? candidate.primaryDisplay(selected);
    final (answer, approximate) = splitApproximate(display);
    final match = _quantity.firstMatch(answer);
    // "4 weeks 3 days" is not one number with a unit.
    final quantity = date && match?[2]?.contains(RegExp(r'\d')) == true
        ? null
        : match;
    final expression = currency
        ? _currencyExpression(candidate) ?? candidate.interpretation
        : programmer || approximate
        ? (approximate ? candidate.interpretation : candidate.normalized)
        : float != null
        ? '${candidate.value?.str('inputDecimal')} → ${float.str('format')}'
        : candidate.interpretation.isEmpty
        ? candidate.normalized
        : candidate.interpretation;
    return LauncherAnswerCard(
      expression: programmer
          ? '$expression (${controller.settings.shortLabel})'
          : expression,
      value: time == null
          ? _groupInteger(quantity?[1] ?? answer)
          : (selected == 'iso' || selected == 'unix')
          ? display
          : _clockText(pinned ? display : time.str('targetCivil') ?? display),
      unit: time == null
          ? (quantity?[2] ??
                (selected == 'iso' ? candidate.value?.str('weekday') : null) ??
                '')
          : pinned
          ? selected!.substring(7)
          : _timeDate(time),
      alternatives: programmer || float != null
          ? const []
          : [
              for (final format in chipFormats)
                splitApproximate(format.label).$1,
            ],
      selectedAlternative: chipFormats.indexWhere(
        (format) => format.id == selected,
      ),
      onAlternativeSelected: (index) =>
          controller.selectFormat(chipFormats[index].id),
      approximate: approximate,
      onCopy: onCopy,
      details: [
        if (programmer) ...[
          _FormatTable(
            inset: true,
            rows: [
              for (final format in candidate.formats) (format.id, format.label),
            ],
            selected: selected,
            onSelect: controller.selectFormat,
          ),
          if (candidate.formatById('binary') case final binary?)
            _BitsPanel(
              groups: [
                (
                  l10n.bitLayout(
                    layout: candidate.value?.str('bitWidth') ?? '',
                  ),
                  binary.copyText
                      .replaceFirst('0b', '')
                      .replaceAll('_', '')
                      .padLeft(controller.settings.bitWidth, '0'),
                ),
              ],
            ),
          _ProgrammerBar(controller: controller, shortcuts: shortcuts),
        ],
        if (float != null) _FloatBitsStrip(value: float),
        if (currency)
          _CurrencyProvenance(
            candidate: candidate,
            refreshing: controller.refreshingRates,
            refreshFailed: controller.rateRefreshFailed,
            onRefresh: controller.refreshRates,
          ),
        if (onApplyCorrection != null ||
            (controller.warningDiagnostics.isNotEmpty && !currency))
          _NoticeBanner(
            warnings: controller.warningDiagnostics,
            correctionEdit: controller.pendingCorrectionEdit,
            onApplyCorrection: onApplyCorrection,
          ),
        if (candidate.kind == 'unit_conversion' &&
            controller.candidates.length > 1)
          Text(
            l10n.readAs(assumptions: candidate.assumptions.join(', ')),
            style: const TextStyle(fontSize: 12),
          ),
        if (date)
          for (final assumption in candidate.assumptions)
            Text(assumption, style: const TextStyle(fontSize: 12)),
        if (candidate.kind == 'chemistry_conversion' &&
            candidate.assumptions.isNotEmpty)
          Text(
            candidate.assumptions.join(', '),
            style: const TextStyle(fontSize: 12),
          ),
      ],
    );
  }
}

String _clockText(String civil) =>
    RegExp(r'\d{2}:\d{2}').firstMatch(civil)?.group(0) ?? civil;

String _timeDate(CalculatorValue value) {
  final target = DateTime.tryParse(value.str('targetCivil') ?? '');
  final source = DateTime.tryParse(value.str('sourceCivil') ?? '');
  if (target == null) return value.str('targetZoneId') ?? '';
  final rollover = source == null
      ? 0
      : DateTime.utc(target.year, target.month, target.day)
            .difference(DateTime.utc(source.year, source.month, source.day))
            .inDays;
  return [
    DateFormat.MMMEd(remyaIntlLocale).format(target),
    if (rollover == 1) l10n.nextDay else if (rollover == -1) l10n.previousDay,
  ].join(' ');
}

String _shortDecimal(String? decimal) {
  if (decimal == null) return '';
  if (decimal.length <= 15) return decimal;
  final value = double.tryParse(decimal);
  return value == null || !value.isFinite
      ? decimal
      : value.toStringAsPrecision(11);
}

class _FormatTable extends StatelessWidget {
  const _FormatTable({
    required this.rows,
    required this.selected,
    required this.onSelect,
    this.title,
    this.inset = false,
  });
  final List<(String, String)> rows;
  final String? selected;
  final ValueChanged<String> onSelect;
  final String? title;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: inset ? colors.surfaceContainer : Colors.transparent,
      borderRadius: .circular(16),
      child: Padding(
        padding: .all(inset ? 6 : 0),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            if (title case final title?) LauncherSectionHeader(title),
            for (final (index, (id, label)) in rows.indexed)
              InkWell(
                borderRadius: .circular(10),
                onTap: () => onSelect(id),
                child: Ink(
                  decoration: BoxDecoration(
                    color: selected == id ? colors.secondaryContainer : null,
                    borderRadius: .circular(10),
                  ),
                  child: Padding(
                    padding: const .symmetric(horizontal: 12, vertical: 6),
                    child: Row(
                      spacing: 8,
                      children: [
                        SizedBox(
                          width: 54,
                          child: Text(
                            switch (id) {
                              'decimal' => 'DEC',
                              'octal' => 'OCT',
                              'binary' => 'BIN',
                              _ => id.toUpperCase(),
                            },
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            label,
                            style: RemyaFonts.of(context).monospace
                                .copyWith(color: colors.onSurface),
                          ),
                        ),
                        RemyaKeycap('${index + 1}', compact: true),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgrammerBar extends StatelessWidget {
  const _ProgrammerBar({required this.controller, required this.shortcuts});

  final CalculatorController controller;
  final LauncherShortcuts shortcuts;

  @override
  Widget build(BuildContext context) {
    final settings = controller.settings;
    final bitWidthKeys = shortcuts.keycapsOf(.calculatorCycleBitWidth);
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: .center,
      children: [
        for (final (width, signed) in [
          (8, false),
          (16, false),
          (32, false),
          (64, false),
          (32, true),
          if (settings.bitWidth == 128 ||
              settings.signed && settings.bitWidth != 32)
            (settings.bitWidth, settings.signed),
        ])
          _SettingPill(
            label: '${signed ? 'i' : 'u'}$width',
            selected: settings.bitWidth == width && settings.signed == signed,
            onPressed: () =>
                controller.setProgrammerMode(width, signed: signed),
          ),
        if (bitWidthKeys.isNotEmpty)
          RemyaKeyHint(bitWidthKeys, label: l10n.bitWidth),
      ],
    );
  }
}

class _SettingPill extends StatelessWidget {
  const _SettingPill({
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(10),
      side: BorderSide(color: colors.outlineVariant),
    );
    return Material(
      color: selected ? colors.onPrimaryContainer : colors.primaryContainer,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onPressed,
        child: Padding(
          padding: const .symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: .w500,
              color: selected
                  ? colors.primaryContainer
                  : colors.onPrimaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatBitsStrip extends StatelessWidget {
  const _FloatBitsStrip({required this.value});

  final CalculatorValue value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Text(
          [
            if (value.str('bitsHex') case final bits?)
              l10n.storedAs(bits: bits),
            if (value.str('absoluteError') case final error?)
              l10n.absoluteError(
                error:
                    '$error${switch (value.str('relativeErrorPercent')) {
                      final percent? => ' ($percent%)',
                      null => '',
                    }}',
              ),
          ].join(', '),
          style: const TextStyle(fontSize: 12),
        ),
        _BitsPanel(
          groups: [
            if (value.str('signBit') case final bits?) (l10n.sign, bits),
            if (value.str('exponentBits') case final bits?)
              (l10n.exponent, bits),
            if (value.str('fractionBits') case final bits?)
              (l10n.mantissa, bits),
          ],
        ),
      ],
    );
  }
}

class _BitsPanel extends StatelessWidget {
  const _BitsPanel({required this.groups});
  final List<(String, String)> groups;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const .all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: .circular(16),
      ),
      child: Wrap(
        alignment: .center,
        spacing: 18,
        runSpacing: 6,
        children: [
          for (final (label, bits) in groups)
            Column(
              mainAxisSize: .min,
              spacing: 4,
              children: [
                Wrap(
                  alignment: .center,
                  spacing: 2,
                  runSpacing: 3,
                  children: [
                    for (final bit in bits.split(''))
                      Container(
                        padding: const .symmetric(horizontal: 3, vertical: 2),
                        decoration: BoxDecoration(
                          color: bit == '1'
                              ? (label == 'exponent'
                                    ? colors.tertiaryContainer
                                    : colors.primaryContainer)
                              : null,
                          border: Border.all(color: colors.outlineVariant),
                          borderRadius: .circular(3),
                        ),
                        child: Text(
                          bit,
                          style: RemyaFonts.of(context).monospace.copyWith(
                            fontSize: 10,
                            color: bit == '1'
                                ? (label == 'exponent'
                                      ? colors.onTertiaryContainer
                                      : colors.onPrimaryContainer)
                                : colors.onSurface,
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PinnedZones extends StatelessWidget {
  const _PinnedZones({required this.candidate, required this.onSelect});
  final CalculatorCandidate candidate;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final pinned = candidate.formats.where(
      (format) => format.id.startsWith('pinned:'),
    );
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        if (pinned.isNotEmpty) LauncherSectionHeader(l10n.pinnedZonesHeading),
        for (final format in pinned)
          LauncherResultRow(
            title: TextSpan(
              text:
                  '${format.id.substring(7).split('/').last.replaceAll('_', ' ')}  ${_clockText(format.label)}',
            ),
            subtitle: format.label
                .substring(_clockText(format.label).length)
                .trim(),
            leading: const LauncherSymbolTile(.schedule),
            onPressed: () => onSelect(format.id),
          ),
      ],
    );
  }
}

class _ExpressionReferences extends StatelessWidget {
  const _ExpressionReferences({required this.expression});
  final String expression;

  @override
  Widget build(BuildContext context) {
    final hasRoot = RegExp(r'\bsqrt\b').hasMatch(expression);
    final hasPi =
        expression.contains('π') ||
        RegExp(r'(?<![a-zA-Z_])pi\b').hasMatch(expression);
    if (!hasRoot && !hasPi) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        LauncherSectionHeader(l10n.inThisExpressionHeading),
        if (hasRoot)
          LauncherResultRow(
            title: const TextSpan(text: 'sqrt(x)'),
            subtitle: l10n.squareRoot,
            leading: const LauncherSymbolTile(.functions),
          ),
        if (hasPi)
          const LauncherResultRow(
            title: TextSpan(text: 'π'),
            subtitle: 'Pi = 3.141592653589793…',
            leading: LauncherSymbolTile(.pi),
          ),
      ],
    );
  }
}

class _CompletionPreview extends StatelessWidget {
  const _CompletionPreview({required this.query, required this.completion});
  final String query;
  final CalculatorCompletion completion;

  @override
  Widget build(BuildContext context) {
    final value = completion.edit?.applyTo(TextEditingValue(text: query));
    if (value == null) return const SizedBox.shrink();
    return Container(
      padding: const .symmetric(horizontal: 24, vertical: 18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: .circular(28),
      ),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 6,
        children: [
          Text(l10n.previewWithTheSelectedCompletion),
          Text(value.text, style: Theme.of(context).textTheme.headlineSmall),
        ],
      ),
    );
  }
}

class _FavouriteCurrencies extends StatelessWidget {
  const _FavouriteCurrencies({required this.candidate});
  final CalculatorCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final rows = candidate.value?.raw['favourites'];
    if (rows is! List || rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        LauncherSectionHeader(l10n.favouriteCurrenciesHeading),
        for (final row in rows.whereType<Map>())
          LauncherResultRow(
            title: TextSpan(text: row['display']?.toString()),
            subtitle: row['name']?.toString() ?? '',
            leading: switch (currencyFlag(row['currency']?.toString() ?? '')) {
              final flag? => ExcludeSemantics(
                child: Center(
                  child: Text(
                    flag,
                    textScaler: TextScaler.noScaling,
                    style: RemyaFonts.of(context).emoji.copyWith(fontSize: 26),
                  ),
                ),
              ),
              null => const LauncherSymbolTile(.money),
            },
            trailing: Text(row['currency']?.toString() ?? ''),
          ),
      ],
    );
  }
}

class _CurrencyProvenance extends StatelessWidget {
  const _CurrencyProvenance({
    required this.candidate,
    required this.refreshing,
    required this.refreshFailed,
    required this.onRefresh,
  });

  final CalculatorCandidate candidate;
  final bool refreshing;
  final bool refreshFailed;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onPrimaryContainer;
    final value = candidate.value;
    final effective = DateTime.tryParse(value?.str('effectiveDate') ?? '');
    final date = effective == null
        ? null
        : MaterialLocalizations.of(context).formatShortDate(effective);
    final source = date == null ? l10n.ecbRate : l10n.ecbRateFrom(date: date);

    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            spacing: 2,
            children: [
              if (value?.str('rateDecimal') case final rate?)
                Text(
                  '1 ${value?.str('source')} = ${_shortRate(rate)} ${value?.str('target')}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
                ),
              Text(
                refreshing
                    ? l10n.sourceUpdatingRates(source: source)
                    : refreshFailed
                    ? date == null
                          ? l10n.usingSavedRates
                          : l10n.usingRatesFrom(date: date)
                    : source,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: refreshFailed
                      ? theme.colorScheme.error
                      : foreground.withValues(alpha: .75),
                ),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: refreshing ? null : onRefresh,
          child: Text(l10n.refresh),
        ),
      ],
    );
  }
}

/// Six significant digits; the Precise format keeps the rest.
String _shortRate(String decimal) {
  final short = double.tryParse(decimal)?.toStringAsPrecision(6);
  if (short == null || short.contains('e')) return decimal;
  return short.contains('.')
      ? short.replaceFirst(RegExp(r'\.?0+$'), '')
      : short;
}

class _CandidateList extends StatelessWidget {
  const _CandidateList({
    required this.candidates,
    required this.selectedId,
    required this.onSelected,
    required this.onActions,
  });

  final List<CalculatorCandidate> candidates;
  final String? selectedId;
  final ValueChanged<String> onSelected;
  final ValueChanged<String> onActions;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      LauncherSectionHeader(l10n.otherReadingsHeading),
      for (final candidate in candidates)
        LauncherResultRow(
          title: _resultSpan(context, candidate.primaryDisplay()),
          subtitle: [
            if (_currencyExpression(candidate) case final expression?)
              expression
            else if (candidate.interpretation.isNotEmpty)
              candidate.interpretation,
            if (candidate.assumptions.isNotEmpty)
              '(${candidate.assumptions.join(', ')})',
          ].join(' '),
          leading: LauncherSymbolTile(
            _iconForKind(candidate.kind),
            selected: candidate.id == selectedId,
          ),
          trailing: switch (CalculatorType.forKind(candidate.kind)) {
            final type? => Text(
              type.label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            null => null,
          },
          selected: candidate.id == selectedId,
          onPressed: () => onSelected(candidate.id),
          onSecondaryTap: () => onActions(candidate.id),
        ),
    ],
  );
}

class _CompletionList extends StatelessWidget {
  const _CompletionList({
    required this.completions,
    required this.selectedIndex,
    required this.onApply,
  });

  final List<CalculatorCompletion> completions;
  final int selectedIndex;
  final ValueChanged<CalculatorCompletion> onApply;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      LauncherSectionHeader(
        l10n.completionsHeading,
        trailing: RemyaKeyHint(const ['→'], label: l10n.accept),
      ),
      for (final (index, completion) in completions.indexed)
        LauncherResultRow(
          title: TextSpan(text: completion.label),
          subtitle: [completion.kind, ?completion.subtitle].join(', '),
          leading: LauncherSymbolTile(
            completion.kind == 'correction' ? .swap : .straighten,
            selected: index == selectedIndex,
          ),
          trailing: index == selectedIndex ? const RemyaKeyHint(['→']) : null,
          selected: index == selectedIndex,
          onPressed: () => onApply(completion),
        ),
    ],
  );
}

class _CatalogList extends StatelessWidget {
  const _CatalogList({
    required this.entries,
    required this.selectedIndex,
    required this.onInsert,
    required this.onActions,
  });

  final List<CalculatorCatalogEntry> entries;
  final int selectedIndex;
  final ValueChanged<CalculatorCatalogEntry> onInsert;
  final ValueChanged<int> onActions;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      LauncherSectionHeader(
        l10n.catalogHeading,
        trailing: RemyaKeyHint(const ['→'], label: l10n.insert),
      ),
      for (final (index, entry) in entries.indexed)
        LauncherResultRow(
          title: TextSpan(
            text: entry.symbol.isNotEmpty && entry.symbol != entry.name
                ? '${entry.name} (${entry.symbol})'
                : entry.name,
          ),
          subtitle: [
            entry.kind,
            if (entry.description.isNotEmpty) entry.description,
            if (entry.example case final ex?) 'e.g. $ex',
          ].join(', '),
          leading: LauncherSymbolTile(switch (entry.kind) {
            'constant' => .pi,
            'function' => .functions,
            _ => .straighten,
          }, selected: index == selectedIndex),
          trailing: index == selectedIndex ? const RemyaKeyHint(['→']) : null,
          selected: index == selectedIndex,
          onPressed: () => onInsert(entry),
          onSecondaryTap: () => onActions(index),
        ),
    ],
  );
}

class _HistoryView extends StatelessWidget {
  const _HistoryView({
    required this.controller,
    required this.compact,
    required this.onCopy,
    required this.onEdit,
    this.onClearHistory,
    this.relatedKind,
    this.onActions,
  });

  final CalculatorController controller;
  final bool compact;
  final ValueChanged<String> onCopy;
  final ValueChanged<String> onEdit;
  final VoidCallback? onClearHistory;
  final String? relatedKind;
  final VoidCallback? onActions;

  @override
  Widget build(BuildContext context) {
    final entries = relatedKind == null
        ? controller.historyEntries
        : controller.historyEntries
              .where((entry) => entry.candidate?.kind == relatedKind)
              .take(3)
              .toList();
    final variables = relatedKind == null
        ? controller.variableEntries
        : const <CalculatorVariableEntry>[];
    if (relatedKind != null && entries.isEmpty) return const SizedBox.shrink();
    final examples = relatedKind == null
        ? controller.examples
        : const <CalculatorExample>[];
    if (entries.isEmpty && variables.isEmpty && examples.isEmpty) {
      return LinearProgressIndicator(
        semanticsLabel: l10n.loadingCalculatorHistory,
      );
    }
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (variables.isNotEmpty) ...[
          LauncherSectionHeader(l10n.variablesHeading),
          for (final variable in variables)
            LauncherResultRow(
              title: TextSpan(
                text: '${variable.name} = ${variable.expression}',
              ),
              subtitle: l10n.variable,
              leading: const LauncherSymbolTile(.dataObject),
              trailing: IconButton(
                icon: const LauncherIcon(.trash),
                tooltip: l10n.deleteNamed(name: variable.name),
                onPressed: () => controller.deleteVariable(variable.name),
              ),
              onPressed: () => onEdit(variable.name),
            ),
        ],
        if (entries.isNotEmpty) ...[
          LauncherSectionHeader(
            l10n.historyHeading,
            trailing: Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                RemyaKeyHint(const ['↑', '↓'], label: l10n.select),
                if (onClearHistory != null)
                  TextButton(
                    onPressed: onClearHistory,
                    child: Text(l10n.clear),
                  ),
              ],
            ),
          ),
          for (final entry in entries)
            LauncherActionVisibility(
              selected: entry.historyId == controller.selectedHistoryId,
              child: _HistoryRow(
                entry: entry,
                selected: entry.historyId == controller.selectedHistoryId,
                compact: compact,
                onSelect: () => controller.selectHistory(entry.historyId),
                onSecondaryTap: switch (onActions) {
                  final openActions? => () {
                    controller.selectHistory(entry.historyId);
                    openActions();
                  },
                  null => null,
                },
                onCopy: () => onCopy(entry.copyText),
                onEdit: () => onEdit(entry.query),
                onTogglePin: () => controller.setHistoryPinned(
                  entry.historyId,
                  pinned: !entry.isPinned,
                ),
              ),
            ),
        ],
        if (examples.isNotEmpty) ...[
          LauncherSectionHeader(
            l10n.examplesHeading,
            trailing: entries.isEmpty
                ? RemyaKeyHint(const ['↑', '↓'], label: l10n.select)
                : null,
          ),
          for (final example in examples)
            LauncherActionVisibility(
              selected: example == controller.selectedExample,
              child: LauncherResultRow(
                title: TextSpan(text: example.query),
                subtitle: example.description,
                leading: LauncherSymbolTile(
                  example.icon,
                  selected: example == controller.selectedExample,
                ),
                trailing: example == controller.selectedExample
                    ? RemyaKeyHint(const ['↵'], label: l10n.use)
                    : null,
                selected: example == controller.selectedExample,
                onPressed: () => onEdit(example.query),
              ),
            ),
        ],
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.selected,
    required this.compact,
    required this.onSelect,
    required this.onSecondaryTap,
    required this.onCopy,
    required this.onEdit,
    required this.onTogglePin,
  });

  final CalculatorHistoryEntry entry;
  final bool selected;
  final bool compact;
  final VoidCallback onSelect;
  final VoidCallback? onSecondaryTap;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context) => LauncherResultRow(
    title: _resultSpan(context, entry.retainedResult),
    subtitle: entry.isPinned
        ? l10n.pinnedQuery(query: entry.query)
        : entry.query,
    leading: LauncherSymbolTile(
      entry.isPinned ? .star : .history,
      selected: selected,
    ),
    selected: selected,
    monospaced: entry.candidate?.kind == 'programmer',
    trailing: selected && !compact
        ? Row(
            mainAxisSize: .min,
            spacing: 4,
            children: [
              TextButton(
                onPressed: onTogglePin,
                child: Text(entry.isPinned ? l10n.unpin : l10n.pin),
              ),
              TextButton(onPressed: onEdit, child: Text(l10n.edit)),
              TextButton(onPressed: onCopy, child: Text(l10n.copy2)),
            ],
          )
        : null,
    onPressed: onSelect,
    onSecondaryTap: onSecondaryTap,
  );
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.warnings,
    required this.correctionEdit,
    this.onApplyCorrection,
  });

  final List<CalculatorDiagnostic> warnings;
  final CalculatorTextEdit? correctionEdit;
  final VoidCallback? onApplyCorrection;

  @override
  Widget build(BuildContext context) {
    final message = warnings.isNotEmpty
        ? warnings.map((w) => w.displayMessage).join('. ')
        : correctionEdit != null
        ? l10n.suggestedFix(fix: correctionEdit!.text)
        : '';
    if (message.isEmpty) return const SizedBox.shrink();
    return Row(
      spacing: 8,
      children: [
        const LauncherIcon(.bolt, size: 14),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 12))),
        if (onApplyCorrection != null)
          InkWell(
            onTap: onApplyCorrection,
            borderRadius: .circular(8),
            child: Padding(
              padding: const .symmetric(horizontal: 6, vertical: 2),
              child: RemyaKeyHint(const ['→'], label: l10n.applyFix),
            ),
          ),
      ],
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({
    required this.diagnostics,
    required this.selectedIndex,
    required this.onSuggestionSelected,
    this.refreshingRates = false,
    this.rateRefreshFailed = false,
    this.onRefreshRates,
  });

  final List<CalculatorDiagnostic> diagnostics;
  final int selectedIndex;
  final ValueChanged<CalculatorSuggestion> onSuggestionSelected;
  final bool refreshingRates;
  final bool rateRefreshFailed;
  final VoidCallback? onRefreshRates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final primary = diagnostics.firstOrNull;
    final suggestions = [for (final diag in diagnostics) ...diag.suggestions];
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Container(
          padding: const .symmetric(horizontal: 24, vertical: 18),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: .circular(28),
          ),
          child: Column(
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Row(
                spacing: 8,
                children: [
                  LauncherIcon(.warning, size: 18, color: colors.error),
                  Expanded(
                    child: Text(
                      primary?.displayMessage ??
                          l10n.unableToEvaluateExpression,
                      style: TextStyle(color: colors.error, fontWeight: .w600),
                    ),
                  ),
                  if (onRefreshRates != null)
                    TextButton(
                      onPressed: onRefreshRates,
                      child: Text(l10n.refreshRates),
                    ),
                ],
              ),
              if (primary?.code == 'dimension_mismatch')
                Text(
                  l10n.chooseAUnitWithTheSameDimension,
                  style: theme.textTheme.bodySmall,
                ),
              if (primary case CalculatorDiagnostic(
                code: 'type_mismatch',
                :final type?,
              ))
                Text(
                  l10n.tryExample(example: type.sample),
                  style: theme.textTheme.bodySmall,
                ),
              if (onRefreshRates != null &&
                  (refreshingRates || rateRefreshFailed))
                Text(
                  refreshingRates
                      ? l10n.updatingRates2
                      : l10n.couldntUpdateExchangeRates,
                ),
            ],
          ),
        ),
        if (suggestions.isNotEmpty) ...[
          LauncherSectionHeader(l10n.tryInsteadHeading),
          for (final (index, suggestion) in suggestions.indexed)
            LauncherResultRow(
              title: TextSpan(text: suggestion.label),
              subtitle: primary?.code == 'dimension_mismatch'
                  ? (suggestion.label.contains('×')
                        ? l10n.weightUnderStandardGravity
                        : l10n.sameDimension)
                  : suggestion.detail,
              leading: LauncherSymbolTile(
                suggestion.label.contains('×')
                    ? .functions
                    : primary?.type?.icon ?? .straighten,
              ),
              selected: index == selectedIndex,
              trailing: index == selectedIndex
                  ? RemyaKeyHint(const ['↵'], label: l10n.use)
                  : null,
              onPressed: () => onSuggestionSelected(suggestion),
            ),
        ],
      ],
    );
  }
}

class _UnavailableBanner extends StatelessWidget {
  const _UnavailableBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: .center,
    children: [
      Padding(
        padding: const .symmetric(horizontal: 12, vertical: 12),
        child: Text(message, style: Theme.of(context).textTheme.bodySmall),
      ),
      TextButton(onPressed: onRetry, child: Text(l10n.retry)),
    ],
  );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(horizontal: 12, vertical: 12),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

LauncherIconName _iconForKind(String kind) => switch (kind) {
  'date' => .event,
  'programmer' || 'float_format' => .memory,
  'time_conversion' => .schedule,
  'currency' => .money,
  'unit_conversion' => .straighten,
  _ => .calculate,
};
