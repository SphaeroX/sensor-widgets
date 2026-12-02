import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/data/storage/shared_widget_store.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/sensor_query_item.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/controllers/history_detail_controller.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

class MockStore extends Mock implements SharedWidgetStore {}

Map<String, dynamic> series(String column, List<List<Object>> values) => {
  'results': [
    {
      'statement_id': 0,
      'series': [
        {
          'name': 'climate',
          'columns': ['time', column],
          'values': values,
        },
      ],
    },
  ],
};

void main() {
  const conn = InfluxConnection(
    id: 'c',
    name: 'x',
    url: 'https://example.com',
    database: 'db',
  );
  late MockApi api;
  late MockConnRepo connRepo;
  late ProviderContainer container;
  final queries = <String>[];

  setUp(() {
    queries.clear();
    api = MockApi();
    final widgetRepo = MockWidgetRepo();
    connRepo = MockConnRepo();
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => []);
    when(() => connRepo.getConnections()).thenAnswer((_) async => [conn]);
    when(() => connRepo.getConnection('c')).thenAnswer((_) async => conn);
    when(() => connRepo.getToken('c')).thenAnswer((_) async => 'tok');
    when(
      () => api.query(
        connection: conn,
        token: 'tok',
        influxQl: any(named: 'influxQl'),
      ),
    ).thenAnswer((invocation) async {
      final q = invocation.namedArguments[#influxQl] as String;
      queries.add(q);
      if (q.contains('"hum"')) {
        return series('mean', [
          [1000, 40.0],
          [2000, 42.0],
        ]);
      }
      return series('mean', [
        [1000, 20.0],
        [2000, 21.5],
        [3000, 21.0],
      ]);
    });
    container = ProviderContainer(
      overrides: [
        widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
        connectionRepositoryProvider.overrideWithValue(connRepo),
        influxApiClientProvider.overrideWithValue(api),
        sharedWidgetStoreProvider.overrideWithValue(MockStore()),
      ],
    );
  });

  tearDown(() => container.dispose());

  const single = WidgetDefinition(
    id: 'w',
    type: WidgetType.singleValue,
    title: 'Temperatur',
    connectionId: 'c',
    measurement: 'climate',
    field: 'temp',
    unit: '°C',
  );

  test('loads the series of the selected range', () async {
    final result = await container.read(
      historyDetailProvider(
        const HistoryDetailRequest(widget: single, range: '7d'),
      ).future,
    );

    expect(result, hasLength(1));
    expect(result.single.label, 'Temperatur');
    expect(result.single.unit, '°C');
    expect(result.single.points.map((p) => p.value), [20.0, 21.5, 21.0]);
    expect(result.single.stats!.max.value, 21.5);
    expect(queries.single, contains('now() - 7d'));
    expect(queries.single, contains('GROUP BY time(1h)'));
  });

  test('multi value loads one series per row', () async {
    const multi = WidgetDefinition(
      id: 'm',
      type: WidgetType.multiValue,
      title: 'Raum',
      connectionId: 'c',
      measurement: 'climate',
      items: [
        SensorQueryItem(field: 'temp', label: 'Temperatur'),
        SensorQueryItem(field: 'hum', label: 'Feuchte'),
      ],
    );

    final result = await container.read(
      historyDetailProvider(
        const HistoryDetailRequest(widget: multi, range: '24h'),
      ).future,
    );

    expect(result.map((s) => s.label), ['Temperatur', 'Feuchte']);
    expect(result[1].points.map((p) => p.value), [40.0, 42.0]);
  });

  test('a missing token becomes a readable error, not an exception', () async {
    when(() => connRepo.getToken('c')).thenAnswer((_) async => null);

    final result = await container.read(
      historyDetailProvider(
        const HistoryDetailRequest(widget: single, range: '24h'),
      ).future,
    );

    expect(result.single.hasError, isTrue);
    expect(result.single.errorMessage, isNotEmpty);
    expect(result.single.errorMessage, isNot(contains('tok')));
  });

  test('requests with equal widget and range share one provider', () {
    expect(
      const HistoryDetailRequest(widget: single, range: '6h'),
      const HistoryDetailRequest(widget: single, range: '6h'),
    );
    expect(
      const HistoryDetailRequest(widget: single, range: '6h'),
      isNot(const HistoryDetailRequest(widget: single, range: '1h')),
    );
  });
}
