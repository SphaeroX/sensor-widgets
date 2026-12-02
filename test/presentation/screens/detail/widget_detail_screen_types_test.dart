import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/app.dart';
import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/data/storage/shared_widget_store.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/sensor_data_point.dart';
import 'package:sensor_widgets/domain/models/sensor_query_item.dart';
import 'package:sensor_widgets/domain/models/threshold_rule.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/controllers/history_detail_controller.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/detail/widget_detail_screen.dart';
import 'package:sensor_widgets/presentation/widgets/chart/interactive_history_chart.dart';

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

class MockStore extends Mock implements SharedWidgetStore {}

SensorDataPoint p(int minute, double value, [String field = 'f']) =>
    SensorDataPoint(
      timestamp: DateTime(
        2026,
        12,
        1,
        12,
      ).toUtc().add(Duration(minutes: minute)),
      value: value,
      field: field,
    );

void main() {
  Future<void> pump(
    WidgetTester tester,
    WidgetDefinition widget,
    List<DetailSeries> series, {
    String? itemField,
  }) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final widgetRepo = MockWidgetRepo();
    final connRepo = MockConnRepo();
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => [widget]);
    when(() => connRepo.getConnections()).thenAnswer((_) async => []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
          connectionRepositoryProvider.overrideWithValue(connRepo),
          influxApiClientProvider.overrideWithValue(MockApi()),
          sharedWidgetStoreProvider.overrideWithValue(MockStore()),
          historyDetailProvider.overrideWith((ref, request) async => series),
        ],
        child: SensorWidgetsApp(
          home: WidgetDetailScreen(widgetDef: widget, itemField: itemField),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  InteractiveHistoryChart chartAt(WidgetTester tester, int index) => tester
      .widgetList<InteractiveHistoryChart>(find.byType(InteractiveHistoryChart))
      .elementAt(index);

  testWidgets('gauge draws its color zones and fixed scale', (tester) async {
    const gauge = WidgetDefinition(
      id: 'g',
      type: WidgetType.gaugeBar,
      title: 'CO2',
      connectionId: 'c',
      measurement: 'air',
      field: 'co2',
      min: 400,
      max: 2000,
      thresholds: [
        ThresholdRule(
          operator: ThresholdOperator.greaterThan,
          value: 1400,
          color: '#FF0000',
        ),
        ThresholdRule(
          operator: ThresholdOperator.greaterThan,
          value: 1000,
          color: '#FFCC00',
        ),
      ],
    );
    await pump(tester, gauge, [
      DetailSeries(
        key: 'value',
        label: 'CO2',
        points: [p(0, 600), p(10, 1200), p(20, 900)],
      ),
    ]);

    final overlays = chartAt(tester, 0).overlays;
    expect(overlays.minValue, 400);
    expect(overlays.maxValue, 2000);
    expect(overlays.bands, hasLength(2));
    expect(overlays.bands.first.from, 1000);
    expect(overlays.bands.last.to, 2000);
  });

  testWidgets('indicator lamp shades on-phases and lists switch times', (
    tester,
  ) async {
    const lamp = WidgetDefinition(
      id: 'l',
      type: WidgetType.indicatorLamp,
      title: 'Fenster',
      connectionId: 'c',
      measurement: 'air',
      field: 'co2',
      threshold: ThresholdRule(
        operator: ThresholdOperator.greaterThan,
        value: 1000,
      ),
    );
    await pump(tester, lamp, [
      DetailSeries(
        key: 'value',
        label: 'Fenster',
        points: [p(0, 800), p(10, 1200), p(20, 1300), p(30, 900)],
      ),
    ]);

    final overlays = chartAt(tester, 0).overlays;
    expect(overlays.spans, hasLength(1));
    expect(overlays.lines.single.value, 1000);

    final switches = find.byKey(const Key('detail_lamp_switches'));
    expect(switches, findsOneWidget);
    expect(
      find.descendant(of: switches, matching: find.textContaining('An')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: switches, matching: find.textContaining('Aus')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: switches, matching: find.textContaining('12:30')),
      findsOneWidget,
    );
  });

  const multi = WidgetDefinition(
    id: 'm',
    type: WidgetType.multiValue,
    title: 'Raum',
    connectionId: 'c',
    measurement: 'climate',
    items: [
      SensorQueryItem(field: 'temp', label: 'Temperatur', unit: '°C'),
      SensorQueryItem(field: 'hum', label: 'Feuchte', unit: '%'),
    ],
  );
  final multiSeries = [
    DetailSeries(
      key: 'temp',
      label: 'Temperatur',
      unit: '°C',
      decimalPlaces: 1,
      points: [p(0, 20), p(30, 21.5), p(60, 22)],
    ),
    DetailSeries(
      key: 'hum',
      label: 'Feuchte',
      unit: '%',
      decimalPlaces: 0,
      points: [p(0, 40), p(30, 45), p(60, 50)],
    ),
  ];

  testWidgets('multi value scrubs all rows at the same time', (tester) async {
    await pump(tester, multi, multiSeries);

    expect(find.byType(InteractiveHistoryChart), findsNWidgets(2));
    final rect = tester.getRect(
      find.byKey(InteractiveHistoryChart.plotKey).first,
    );
    final gesture = await tester.startGesture(
      Offset(rect.left + 4, rect.center.dy),
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveTo(Offset(rect.left + rect.width * 0.5, rect.center.dy));
    await tester.pump();

    final headers = find.byKey(WidgetDetailScreen.headerValueKey);
    expect(
      find.descendant(of: headers.at(0), matching: find.text('21.5 °C')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: headers.at(1), matching: find.text('45 %')),
      findsOneWidget,
    );
    expect(chartAt(tester, 1).selectedTime, p(30, 0).timestamp);

    await gesture.up();
    await tester.pump();
    expect(
      find.descendant(of: headers.at(1), matching: find.text('50 %')),
      findsOneWidget,
    );
  });

  testWidgets('a row opened from the widget comes first and is highlighted', (
    tester,
  ) async {
    await pump(tester, multi, multiSeries, itemField: 'hum');

    expect(chartAt(tester, 0).unit, '%');
    expect(
      find.byKey(const Key('detail_series_highlight_hum')),
      findsOneWidget,
    );
  });
}
