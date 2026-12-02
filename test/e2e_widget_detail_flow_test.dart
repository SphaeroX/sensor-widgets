import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/app.dart';
import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/platform/widget_launch_channel.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/data/storage/shared_widget_store.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/sensor_query_item.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/navigation/widget_launch_handler.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/detail/widget_detail_screen.dart';
import 'package:sensor_widgets/presentation/widgets/chart/interactive_history_chart.dart';

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

class MockStore extends Mock implements SharedWidgetStore {}

class FakeLaunchSource implements WidgetLaunchSource {
  String? initial;
  final controller = StreamController<String>.broadcast();

  @override
  Future<String?> initialLink() async => initial;

  @override
  Stream<String> get links => controller.stream;

  Future<void> close() => controller.close();
}

/// Milestone 5 end to end: a widget tap link opens the detail screen, which
/// loads the history through the real controller (only InfluxDB is mocked),
/// switches the range and scrubs the chart; a multi-value row link highlights
/// that row.
void main() {
  const conn = InfluxConnection(
    id: 'c',
    name: 'Home',
    url: 'https://example.com',
    database: 'db',
  );
  const iaq = WidgetDefinition(
    id: 'w_iaq',
    type: WidgetType.historyChart,
    title: 'IAQ Index',
    connectionId: 'c',
    measurement: 'air',
    field: 'iaq',
    unit: 'IAQ',
    decimalPlaces: 0,
    timeRange: '24h',
  );
  const room = WidgetDefinition(
    id: 'w_room',
    type: WidgetType.multiValue,
    title: 'Wohnzimmer',
    connectionId: 'c',
    measurement: 'climate',
    items: [
      SensorQueryItem(field: 'temp', label: 'Temperatur', unit: '°C'),
      SensorQueryItem(field: 'hum', label: 'Feuchte', unit: '%'),
    ],
  );

  final base = DateTime(2026, 12, 1, 12).toUtc().millisecondsSinceEpoch;
  Map<String, dynamic> series(List<double> values) => {
    'results': [
      {
        'statement_id': 0,
        'series': [
          {
            'name': 'm',
            'columns': ['time', 'mean'],
            'values': [
              for (var i = 0; i < values.length; i++)
                [base + i * 30 * 60000, values[i]],
            ],
          },
        ],
      },
    ],
  };

  late FakeLaunchSource source;
  late List<String> queries;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final widgetRepo = MockWidgetRepo();
    final connRepo = MockConnRepo();
    final api = MockApi();
    final store = MockStore();
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => [iaq, room]);
    when(() => connRepo.getConnections()).thenAnswer((_) async => [conn]);
    when(() => connRepo.getConnection('c')).thenAnswer((_) async => conn);
    when(() => connRepo.getToken('c')).thenAnswer((_) async => 'tok');
    when(() => store.saveString(any(), any())).thenAnswer((_) async {});
    when(
      () => api.query(
        connection: conn,
        token: 'tok',
        influxQl: any(named: 'influxQl'),
      ),
    ).thenAnswer((invocation) async {
      final q = invocation.namedArguments[#influxQl] as String;
      queries.add(q);
      if (q.contains('"hum"')) return series([40, 45, 50]);
      if (q.contains('"temp"')) return series([20, 21.5, 22]);
      return series([31, 100, 1, 40]);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          widgetLaunchSourceProvider.overrideWithValue(source),
          widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
          connectionRepositoryProvider.overrideWithValue(connRepo),
          influxApiClientProvider.overrideWithValue(api),
          sharedWidgetStoreProvider.overrideWithValue(store),
        ],
        child: const SensorWidgetsApp(
          home: Scaffold(body: Text('home', key: Key('home'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    source = FakeLaunchSource();
    addTearDown(source.close);
    queries = [];
  });

  Finder header([int index = 0]) =>
      find.byKey(WidgetDetailScreen.headerValueKey).at(index);

  testWidgets('widget tap -> detail -> range -> scrub', (tester) async {
    source.initial = 'influxwidget://widget/w_iaq';
    await pump(tester);

    expect(find.byType(WidgetDetailScreen), findsOneWidget);
    expect(queries.last, contains('now() - 24h'));
    expect(
      find.descendant(of: header(), matching: find.text('40 IAQ')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('detail_range_7d')));
    await tester.pumpAndSettle();
    expect(queries.last, contains('now() - 7d'));
    expect(queries.last, contains('GROUP BY time(1h)'));

    final rect = tester.getRect(find.byKey(InteractiveHistoryChart.plotKey));
    final gesture = await tester.startGesture(
      Offset(rect.left + 4, rect.center.dy),
    );
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveTo(Offset(rect.left + rect.width * 0.36, rect.center.dy));
    await tester.pump();
    expect(
      find.descendant(of: header(), matching: find.text('100 IAQ')),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a multi-value row link highlights that row', (tester) async {
    await pump(tester);

    source.controller.add('influxwidget://widget/w_room?item=hum');
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('detail_series_highlight_hum')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header(0), matching: find.text('50 %')),
      findsOneWidget,
    );
    expect(find.text('Temperatur'), findsOneWidget);
  });
}
