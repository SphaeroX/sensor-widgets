import 'package:sensor_widgets/core/utils/duration_utils.dart';
import 'package:sensor_widgets/domain/models/sensor_query_item.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';

/// One history query of the detail screen with its display metadata.
class DetailQuery {
  final String key;
  final String label;
  final String? unit;
  final int? decimalPlaces;

  /// A `history_chart` definition for the selected range, so the existing
  /// history loading (with formula pipeline and gap policy) is reused.
  final WidgetDefinition definition;

  const DetailQuery({
    required this.key,
    required this.label,
    required this.definition,
    this.unit,
    this.decimalPlaces,
  });
}

/// Maps any widget type to the history queries of its detail screen.
///
/// Single-value types become one series; a multi-value widget becomes one
/// series per row (formula rows with their own formula).
List<DetailQuery> buildDetailQueries(WidgetDefinition widget, String range) {
  final interval = DurationUtils.detailBucketInterval(range);
  final items = widget.items ?? const <SensorQueryItem>[];

  if (widget.type == WidgetType.multiValue && items.isNotEmpty) {
    return [
      for (final item in items)
        DetailQuery(
          key: item.field,
          label: item.label ?? item.field,
          unit: item.unit,
          decimalPlaces: item.decimalPlaces ?? widget.decimalPlaces,
          definition: _history(
            widget,
            range: range,
            interval: interval,
            field: item.field,
            item: item,
          ),
        ),
    ];
  }

  return [
    DetailQuery(
      key: 'value',
      label: widget.title,
      unit: widget.unit,
      decimalPlaces: widget.decimalPlaces,
      definition: _history(
        widget,
        range: range,
        interval: interval,
        field: widget.field,
      ),
    ),
  ];
}

/// A fresh definition (not `copyWith`, which cannot clear the formula).
WidgetDefinition _history(
  WidgetDefinition widget, {
  required String range,
  required String interval,
  required String? field,
  SensorQueryItem? item,
}) {
  final useItemFormula = item != null && item.hasFormula;
  return WidgetDefinition(
    id: widget.id,
    type: WidgetType.historyChart,
    title: item?.label ?? widget.title,
    connectionId: widget.connectionId,
    measurement: widget.measurement,
    field: field,
    tagFilters: widget.tagFilters,
    unit: item?.unit ?? widget.unit,
    decimalPlaces: item?.decimalPlaces ?? widget.decimalPlaces,
    timeRange: range,
    aggregationInterval: interval,
    formula: useItemFormula
        ? item.formula
        : (item == null ? widget.formula : null),
    formulaVariables: useItemFormula
        ? item.formulaVariables
        : (item == null ? widget.formulaVariables : null),
    formulaSteps: useItemFormula
        ? item.formulaSteps
        : (item == null ? widget.formulaSteps : null),
    gapPolicy: widget.gapPolicy,
    chartStyle: widget.chartStyle,
  );
}
