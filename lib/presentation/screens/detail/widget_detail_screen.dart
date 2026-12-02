import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sensor_widgets/core/utils/number_formatter.dart';
import 'package:sensor_widgets/domain/chart/chart_color.dart';
import 'package:sensor_widgets/domain/chart/chart_geometry.dart';
import 'package:sensor_widgets/domain/chart/threshold_segments.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/domain/models/threshold_rule.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/controllers/history_detail_controller.dart';
import 'package:sensor_widgets/presentation/screens/editor/widget_editor_screen.dart';
import 'package:sensor_widgets/presentation/widgets/chart/chart_overlays.dart';
import 'package:sensor_widgets/presentation/widgets/chart/interactive_history_chart.dart';

/// History of one widget, opened from the home screen widget or the dashboard.
///
/// Shows the current value, time range chips, the scrubbable chart and the
/// statistics of the range.
class WidgetDetailScreen extends ConsumerStatefulWidget {
  static const Key headerValueKey = Key('detail_header_value');

  final WidgetDefinition widgetDef;

  /// Multi-value row to highlight (field of a `SensorQueryItem`).
  final String? itemField;

  const WidgetDetailScreen({
    super.key,
    required this.widgetDef,
    this.itemField,
  });

  @override
  ConsumerState<WidgetDetailScreen> createState() => _WidgetDetailScreenState();
}

class _WidgetDetailScreenState extends ConsumerState<WidgetDetailScreen> {
  late String _range = DetailRange.initialFor(widget.widgetDef.timeRange);

  /// Time under the finger; shared by all series (synchronized cursor).
  DateTime? _selectedTime;

  HistoryDetailRequest get _request =>
      HistoryDetailRequest(widget: widget.widgetDef, range: _range);

  /// The row opened from the home screen widget comes first.
  List<DetailSeries> _ordered(List<DetailSeries> series) {
    final item = widget.itemField;
    if (item == null) return series;
    return [
      ...series.where((s) => s.key == item),
      ...series.where((s) => s.key != item),
    ];
  }

  Future<void> _reload() async {
    setState(() => _selectedTime = null);
    ref.invalidate(historyDetailProvider(_request));
    await ref.read(historyDetailProvider(_request).future);
  }

  Widget _highlighted(BuildContext context, DetailSeries s, Widget child) {
    if (widget.itemField == null || s.key != widget.itemField) return child;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: Key('detail_series_highlight_${s.key}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        border: Border.all(color: scheme.primary),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }

  void _openEditor() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WidgetEditorScreen(widgetToEdit: widget.widgetDef),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(historyDetailProvider(_request));

    return Scaffold(
      key: const Key('widget_detail_screen'),
      appBar: AppBar(
        title: Text(widget.widgetDef.title),
        actions: [
          IconButton(
            key: const Key('detail_refresh'),
            tooltip: l10n.detailRefreshTooltip,
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
          IconButton(
            key: const Key('detail_edit'),
            tooltip: l10n.commonEdit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: _openEditor,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _RangeChips(
              selected: _range,
              onSelected: (range) => setState(() {
                _range = range;
                _selectedTime = null;
              }),
            ),
            const SizedBox(height: 16),
            ...async.when(
              loading: () => [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                _Message(text: l10n.commonErrorDetails('$e'), onRetry: _reload),
              ],
              data: (series) => [
                for (final s in _ordered(series)) ...[
                  _highlighted(
                    context,
                    s,
                    _SeriesSection(
                      widgetDef: widget.widgetDef,
                      series: s,
                      compact: series.length > 1,
                      selectedTime: _selectedTime,
                      onSelectionChanged: (i) => setState(
                        () => _selectedTime = i == null
                            ? null
                            : s.points[i].timestamp,
                      ),
                      onRetry: _reload,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RangeChips extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;

  const _RangeChips({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final range in DetailRange.options)
          ChoiceChip(
            key: Key('detail_range_$range'),
            label: Text(range),
            selected: range == selected,
            onSelected: (_) => onSelected(range),
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final VoidCallback? onRetry;

  const _Message({required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              key: const Key('detail_retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context).detailRetry),
            ),
          ],
        ],
      ),
    );
  }
}

/// Header, chart and statistics of one series.
class _SeriesSection extends StatelessWidget {
  final WidgetDefinition widgetDef;
  final DetailSeries series;

  /// Several series (multi value): label above, smaller chart.
  final bool compact;
  final DateTime? selectedTime;
  final ValueChanged<int?> onSelectionChanged;
  final VoidCallback onRetry;

  const _SeriesSection({
    required this.widgetDef,
    required this.series,
    required this.compact,
    required this.selectedTime,
    required this.onSelectionChanged,
    required this.onRetry,
  });

  /// Gauge zones, lamp phases and threshold, aggregate value.
  ChartOverlays _overlays(
    ThemeData theme,
    SeriesStats stats,
    (String, double)? aggregate,
  ) {
    switch (widgetDef.type) {
      case WidgetType.aggregate:
        if (aggregate == null) return ChartOverlays.none;
        return ChartOverlays(
          lines: [
            ChartReferenceLine(
              value: aggregate.$2,
              color: theme.colorScheme.tertiary,
              label: '${aggregate.$1} ${_value(aggregate.$2)}',
            ),
          ],
        );
      case WidgetType.gaugeBar:
        final lo = widgetDef.min ?? stats.min.value;
        final hi = widgetDef.max ?? stats.max.value;
        return ChartOverlays(
          minValue: widgetDef.min,
          maxValue: widgetDef.max,
          bands: [
            for (final band in gaugeBands(
              widgetDef.thresholds ?? const [],
              minValue: lo,
              maxValue: hi,
            ))
              ChartBand(
                from: band.from,
                to: band.to,
                color: Color(parseHexColor(band.color) ?? 0xFF9E9E9E)
                    .withValues(alpha: 0.18),
              ),
          ],
        );
      case WidgetType.indicatorLamp:
        final rule = widgetDef.threshold;
        if (rule == null) return ChartOverlays.none;
        final onColor = _lampColor(rule);
        return ChartOverlays(
          spans: [
            for (final phase in ThresholdPhases.of(series.points, rule))
              if (phase.on)
                ChartTimeSpan(
                  start: phase.start,
                  end: phase.end,
                  color: onColor.withValues(alpha: 0.18),
                ),
          ],
          lines: [
            ChartReferenceLine(
              value: rule.value,
              color: onColor,
              label: _value(rule.value),
            ),
          ],
        );
      case WidgetType.singleValue:
      case WidgetType.historyChart:
      case WidgetType.multiValue:
        return ChartOverlays.none;
    }
  }

  Color _lampColor(ThresholdRule rule) {
    final hex = rule.activeColor ?? rule.color;
    final argb = hex == null ? null : parseHexColor(hex);
    return argb == null ? Colors.green : Color(argb);
  }

  /// Latest lamp switches, newest first.
  Widget? _lampSwitches(BuildContext context, AppLocalizations l10n) {
    final rule = widgetDef.threshold;
    if (widgetDef.type != WidgetType.indicatorLamp || rule == null) {
      return null;
    }
    final switches = ThresholdPhases.switches(series.points, rule).reversed;
    if (switches.isEmpty) return null;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    String time(DateTime t) =>
        DateFormat.MMMEd(locale).add_Hm().format(t.toLocal());
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('detail_lamp_switches'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in switches.take(8))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: s.on ? _lampColor(rule) : theme.disabledColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    s.on
                        ? l10n.detailLampOn(time(s.time))
                        : l10n.detailLampOff(time(s.time)),
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _value(double v) {
    final text = NumberFormatter.format(v, decimalPlaces: series.decimalPlaces);
    final unit = series.unit ?? '';
    return unit.isEmpty ? text : '$text $unit';
  }

  String _time(BuildContext context, SensorDataPoint point) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.MMMEd(locale).add_Hm().format(point.timestamp.toLocal());
  }

  /// Aggregate widgets show their function over the range, not the latest value.
  (String, double)? _aggregate(AppLocalizations l10n, SeriesStats stats) {
    if (widgetDef.type != WidgetType.aggregate) return null;
    switch (widgetDef.aggregateFunction) {
      case 'min':
        return (l10n.detailStatMin, stats.min.value);
      case 'max':
        return (l10n.detailStatMax, stats.max.value);
      default:
        return (l10n.detailStatMean, stats.mean);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final label = compact
        ? Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(series.label, style: theme.textTheme.titleMedium),
          )
        : null;

    if (series.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?label,
          _Message(text: series.errorMessage!, onRetry: onRetry),
        ],
      );
    }
    final stats = series.stats;
    if (stats == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?label,
          _Message(text: l10n.detailNoData),
        ],
      );
    }

    final aggregate = _aggregate(l10n, stats);
    final selected = selectedTime == null
        ? null
        : series.points[ChartGeometry(
            points: series.points,
            left: 0,
            right: 1,
            top: 0,
            bottom: 1,
          ).nearestIndexForTime(selectedTime!)];
    final String headline;
    final String caption;
    if (selected != null) {
      headline = _value(selected.value);
      caption = _time(context, selected);
    } else if (aggregate != null) {
      headline = _value(aggregate.$2);
      caption = l10n.detailAggregateCaption(aggregate.$1);
    } else {
      headline = _value(stats.latest.value);
      caption = l10n.detailLatest(_time(context, stats.latest));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?label,
        Column(
          key: WidgetDetailScreen.headerValueKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              headline,
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            Text(
              caption,
              key: const Key('detail_header_caption'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: compact ? 180 : 260,
          child: InteractiveHistoryChart(
            points: series.points,
            unit: series.unit,
            decimalPlaces: series.decimalPlaces,
            style: widgetDef.chartStyle,
            showTooltip: false,
            overlays: _overlays(theme, stats, aggregate),
            selectedTime: selectedTime,
            onSelectionChanged: onSelectionChanged,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _Stat(
              key: const Key('detail_stat_min'),
              label: l10n.detailStatMin,
              value: _value(stats.min.value),
              time: _time(context, stats.min),
            ),
            _Stat(
              key: const Key('detail_stat_max'),
              label: l10n.detailStatMax,
              value: _value(stats.max.value),
              time: _time(context, stats.max),
            ),
            _Stat(
              key: const Key('detail_stat_mean'),
              label: l10n.detailStatMean,
              value: _value(stats.mean),
            ),
          ],
        ),
        for (final note in series.bucketErrors ?? const <String>[])
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ?_lampSwitches(context, l10n),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String? time;

  const _Stat({super.key, required this.label, required this.value, this.time});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (time != null) Text(time!, style: muted),
        ],
      ),
    );
  }
}
