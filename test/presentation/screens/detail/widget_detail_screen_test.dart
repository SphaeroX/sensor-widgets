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
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/controllers/history_detail_controller.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/detail/widget_detail_screen.dart';
import 'package:sensor_widgets/presentation/screens/editor/widget_editor_screen.dart';
import 'package:sensor_widgets/presentation/widgets/chart/interactive_history_chart.dart';

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

class MockStore extends Mock implements SharedWidgetStore {}

SensorDataPoint p(int minute, double value) => SensorDataPoint(
  timestamp: DateTime(2026, 12, 1, 12).toUtc().add(Duration(minutes: minute)),
  value: value,
  field: 'iaq',
);

void main() {
  const history = WidgetDefinition(
    id: 'w1',
    type: WidgetType.historyChart,
    title: 'IAQ Index',
    connectionId: 'c',
    measurement: 'air',
    field: 'iaq',
    unit: 'IAQ',
    decimalPlaces: 0,
    timeRange: '6h',
  );

  late List<HistoryDetailRequest> requests;
  late List<DetailSeries> Function(HistoryDetailRequest) answer;

  setUp(() {
    requests = [];
    answer = (r) => [
      DetailSeries(
        key: 'value',
        label: r.widget.title,
        unit: 'IAQ',
        decimalPlaces: 0,
        points: [p(0, 31), p(30, 100), p(60, 1), p(90, 40)],
      ),
    ];
  });

  Future<void> pump(
    WidgetTester tester,
    WidgetDefinition widget, {
    Brightness brightness = Brightness.light,
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.view.physicalSize = const Size(420, 900);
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
          historyDetailProvider.overrideWith((ref, request) async {
            requests.add(request);
            return answer(request);
          }),
        ],
        child: SensorWidgetsApp(home: WidgetDetailScreen(widgetDef: widget)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder header() => find.byKey(WidgetDetailScreen.headerValueKey);

  for (final brightness in Brightness.values) {
    testWidgets(
      'shows title, latest value, chart and statistics ($brightness)',
      (tester) async {
        await pump(tester, history, brightness: brightness);

        expect(find.text('IAQ Index'), findsWidgets);
        expect(
          find.descendant(of: header(), matching: find.text('40 IAQ')),
          findsOneWidget,
        );
        expect(find.byType(InteractiveHistoryChart), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_stat_min')),
            matching: find.text('1 IAQ'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_stat_max')),
            matching: find.text('100 IAQ'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('detail_stat_mean')),
            matching: find.text('43 IAQ'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('starts with the widget range and loads another on tap', (
    tester,
  ) async {
    await pump(tester, history);
    expect(requests.last.range, '6h');
    expect(requests.last.widget.id, 'w1');

    await tester.tap(find.byKey(const Key('detail_range_7d')));
    await tester.pumpAndSettle();

    expect(requests.last.range, '7d');
  });

  testWidgets('scrubbing the chart shows the selected value in the header', (
    tester,
  ) async {
    await pump(tester, history);

    final rect = tester.getRect(find.byKey(InteractiveHistoryChart.plotKey));
    final gesture = await tester.startGesture(
      Offset(rect.left + 4, rect.center.dy),
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveTo(Offset(rect.left + rect.width * 0.34, rect.center.dy));
    await tester.pump();

    expect(
      find.descendant(of: header(), matching: find.text('100 IAQ')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pump();
    expect(
      find.descendant(of: header(), matching: find.text('40 IAQ')),
      findsOneWidget,
    );
  });

  testWidgets('a load error is shown with a retry button', (tester) async {
    answer = (r) => const [
      DetailSeries(
        key: 'value',
        label: 'IAQ Index',
        points: [],
        errorMessage: 'Verbindung fehlgeschlagen',
      ),
    ];
    await pump(tester, history);

    expect(find.text('Verbindung fehlgeschlagen'), findsOneWidget);
    final before = requests.length;
    await tester.tap(find.byKey(const Key('detail_retry')));
    await tester.pumpAndSettle();
    expect(requests.length, greaterThan(before));
  });

  testWidgets('an empty range says so', (tester) async {
    answer = (r) => const [
      DetailSeries(key: 'value', label: 'IAQ Index', points: []),
    ];
    await pump(tester, history);
    expect(find.text('Keine Messwerte in diesem Zeitraum.'), findsOneWidget);
  });

  testWidgets('an aggregate shows its function over the range', (tester) async {
    const aggregate = WidgetDefinition(
      id: 'a1',
      type: WidgetType.aggregate,
      title: 'Max IAQ',
      connectionId: 'c',
      measurement: 'air',
      field: 'iaq',
      unit: 'IAQ',
      decimalPlaces: 0,
      timeRange: '24h',
      aggregateFunction: 'max',
    );
    await pump(tester, aggregate);

    expect(
      find.descendant(of: header(), matching: find.text('100 IAQ')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('detail_header_caption')), findsOneWidget);
    expect(find.textContaining('Max im Zeitraum'), findsOneWidget);
  });

  testWidgets('the edit action opens the editor', (tester) async {
    await pump(tester, history);
    await tester.tap(find.byKey(const Key('detail_edit')));
    await tester.pumpAndSettle();
    expect(find.byType(WidgetEditorScreen), findsOneWidget);
  });
}
