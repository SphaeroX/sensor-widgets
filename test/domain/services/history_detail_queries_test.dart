import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/models/formula_variable.dart';
import 'package:sensor_widgets/domain/models/sensor_query_item.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/domain/services/history_detail_queries.dart';

void main() {
  WidgetDefinition base(WidgetType type) => WidgetDefinition(
    id: 'w',
    type: type,
    title: 'Wohnzimmer',
    connectionId: 'c',
    measurement: 'climate',
    field: 'temp',
    unit: '°C',
    decimalPlaces: 1,
    timeRange: '24h',
    aggregationInterval: '1h',
    tagFilters: const {'room': 'living'},
  );

  for (final type in [
    WidgetType.singleValue,
    WidgetType.historyChart,
    WidgetType.aggregate,
    WidgetType.gaugeBar,
    WidgetType.indicatorLamp,
  ]) {
    test('${type.wireName} becomes one history query for the range', () {
      final queries = buildDetailQueries(base(type), '7d');

      expect(queries, hasLength(1));
      final q = queries.single;
      expect(q.key, 'value');
      expect(q.label, 'Wohnzimmer');
      expect(q.unit, '°C');
      expect(q.decimalPlaces, 1);
      expect(q.definition.type, WidgetType.historyChart);
      expect(q.definition.timeRange, '7d');
      expect(q.definition.aggregationInterval, '1h');
      expect(q.definition.field, 'temp');
      expect(q.definition.measurement, 'climate');
      expect(q.definition.tagFilters, {'room': 'living'});
      expect(q.definition.connectionId, 'c');
    });
  }

  test('the interval follows the selected range, not the widget', () {
    final q = buildDetailQueries(base(WidgetType.historyChart), '1h').single;
    expect(q.definition.aggregationInterval, '1m');
  });

  test('a formula widget keeps its formula, variables and gap policy', () {
    final widget = base(WidgetType.historyChart).copyWith(
      formula: 'a / b',
      formulaVariables: const [
        FormulaVariable(name: 'a', field: 'a'),
        FormulaVariable(name: 'b', field: 'b'),
      ],
      gapPolicy: 'previous',
    );
    final q = buildDetailQueries(widget, '6h').single;

    expect(q.definition.formula, 'a / b');
    expect(q.definition.formulaVariables, hasLength(2));
    expect(q.definition.gapPolicy, 'previous');
    expect(q.definition.timeRange, '6h');
  });

  test('multi value becomes one query per row', () {
    const widget = WidgetDefinition(
      id: 'w',
      type: WidgetType.multiValue,
      title: 'Raum',
      connectionId: 'c',
      measurement: 'climate',
      decimalPlaces: 2,
      tagFilters: {'room': 'living'},
      items: [
        SensorQueryItem(field: 'temp', label: 'Temperatur', unit: '°C'),
        SensorQueryItem(field: 'hum', unit: '%', decimalPlaces: 0),
        SensorQueryItem(
          field: 'dew',
          label: 'Taupunkt',
          formula: 't - 2',
          formulaVariables: [FormulaVariable(name: 't', field: 'temp')],
        ),
      ],
    );

    final queries = buildDetailQueries(widget, '24h');

    expect(queries.map((q) => q.key), ['temp', 'hum', 'dew']);
    expect(queries.map((q) => q.label), ['Temperatur', 'hum', 'Taupunkt']);
    expect(queries.map((q) => q.unit), ['°C', '%', null]);
    expect(queries.map((q) => q.decimalPlaces), [2, 0, 2]);
    for (final q in queries) {
      expect(q.definition.type, WidgetType.historyChart);
      expect(q.definition.measurement, 'climate');
      expect(q.definition.tagFilters, {'room': 'living'});
      expect(q.definition.timeRange, '24h');
    }
    expect(queries[0].definition.field, 'temp');
    expect(queries[0].definition.formula, isNull);
    expect(queries[2].definition.formula, 't - 2');
    expect(queries[2].definition.formulaVariables!.single.field, 'temp');
  });

  test('a multi value widget without items falls back to its field', () {
    final widget = base(WidgetType.multiValue);
    final queries = buildDetailQueries(widget, '24h');
    expect(queries.single.definition.field, 'temp');
  });
}
