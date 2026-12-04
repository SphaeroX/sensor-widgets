import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/mcp/mcp_server_core.dart';
import 'package:sensor_widgets/data/mcp/sensor_widgets_mcp_tools.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/domain/errors/influx_exception.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/influx_field_info.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  const conn = InfluxConnection(
    id: 'c1',
    name: 'Home',
    url: 'http://influx:8086',
    database: 'sensors',
  );
  const widget = WidgetDefinition(
    id: 'w1',
    type: WidgetType.singleValue,
    title: 'Temp',
    connectionId: 'c1',
    measurement: 'climate',
    field: 'temperature',
    unit: '°C',
  );

  late MockConnRepo connections;
  late MockWidgetRepo widgets;
  late MockApi api;
  late int changes;
  late Map<String, McpTool> tools;

  setUpAll(() {
    registerFallbackValue(widget);
    registerFallbackValue(conn);
  });

  setUp(() {
    connections = MockConnRepo();
    widgets = MockWidgetRepo();
    api = MockApi();
    changes = 0;
    when(() => connections.getConnections()).thenAnswer((_) async => [conn]);
    when(() => connections.getToken('c1')).thenAnswer((_) async => 'tok');
    when(() => connections.hasToken('c1')).thenAnswer((_) async => true);
    when(() => widgets.getWidgets()).thenAnswer((_) async => [widget]);
    when(() => widgets.saveWidget(any())).thenAnswer((_) async {});
    when(() => widgets.deleteWidget(any())).thenAnswer((_) async {});
    when(() => widgets.reorderWidgets(any())).thenAnswer((_) async {});
    tools = {
      for (final t in buildSensorWidgetsMcpTools(
        connections: connections,
        widgets: widgets,
        api: api,
        l10n: _en,
        formatReference: 'FORMAT REFERENCE',
        newWidgetId: () => 'w-new',
        onDataChanged: () async => changes++,
      ))
        t.name: t,
    };
  });

  Future<String> call(String name, [Map<String, dynamic> args = const {}]) =>
      tools[name]!.run(args);

  Matcher toolError(Object messageMatcher) => throwsA(
    isA<McpToolException>().having((e) => e.message, 'message', messageMatcher),
  );

  test('offers the expected tools, each with an object input schema', () {
    expect(
      tools.keys,
      containsAll([
        'get_widget_format',
        'list_connections',
        'list_widgets',
        'save_widget',
        'delete_widget',
        'reorder_widgets',
        'list_measurements',
        'list_fields',
        'list_tag_keys',
        'list_tag_values',
        'run_query',
      ]),
    );
    for (final t in tools.values) {
      expect(t.inputSchema['type'], 'object', reason: t.name);
      expect(t.description, isNotEmpty, reason: t.name);
    }
  });

  test('get_widget_format returns the format reference', () async {
    expect(await call('get_widget_format'), contains('FORMAT REFERENCE'));
  });

  test('list_connections lists connections without tokens', () async {
    final text = await call('list_connections');
    expect(text, isNot(contains('tok')));
    expect(json.decode(text), [
      {
        'id': 'c1',
        'name': 'Home',
        'url': 'http://influx:8086',
        'database': 'sensors',
        'hasToken': true,
      },
    ]);
  });

  test('list_widgets returns the full widget definitions', () async {
    expect(json.decode(await call('list_widgets')), [widget.toJson()]);
  });

  group('save_widget', () {
    test('creates a widget with a new id on the given connection', () async {
      final text = await call('save_widget', {
        'connectionId': 'c1',
        'widget': {
          'type': 'gauge_bar',
          'title': 'Humidity',
          'measurement': 'climate',
          'field': 'humidity',
          'min': 0,
          'max': 100,
        },
      });

      final saved =
          verify(() => widgets.saveWidget(captureAny())).captured.single
              as WidgetDefinition;
      expect(saved.id, 'w-new');
      expect(saved.connectionId, 'c1');
      expect(saved.type, WidgetType.gaugeBar);
      expect(saved.max, 100);
      expect(changes, 1);
      expect(text, contains('w-new'));
    });

    test('replaces an existing widget, keeping id and connection', () async {
      await call('save_widget', {
        'id': 'w1',
        'widget': {...widget.toJson(), 'id': 'ignored', 'title': 'Living room'},
      });
      final saved =
          verify(() => widgets.saveWidget(captureAny())).captured.single
              as WidgetDefinition;
      expect(saved.id, 'w1');
      expect(saved.connectionId, 'c1');
      expect(saved.title, 'Living room');
      expect(saved.unit, '°C');
    });

    test('can move an existing widget to another connection', () async {
      const other = InfluxConnection(
        id: 'c2',
        name: 'Cloud',
        url: 'https://cloud',
        database: 'db',
      );
      when(() => connections.getConnections())
          .thenAnswer((_) async => [conn, other]);
      await call('save_widget', {
        'id': 'w1',
        'connectionId': 'c2',
        'widget': widget.toJson(),
      });
      final saved =
          verify(() => widgets.saveWidget(captureAny())).captured.single
              as WidgetDefinition;
      expect(saved.connectionId, 'c2');
    });

    test('accepts the widget as a JSON string', () async {
      await call('save_widget', {
        'connectionId': 'c1',
        'widget': json.encode({
          'type': 'single_value',
          'title': 'CO2',
          'measurement': 'climate',
          'field': 'co2',
        }),
      });
      verify(() => widgets.saveWidget(any())).called(1);
    });

    test('rejects an invalid widget with the validator messages and saves '
        'nothing', () async {
      await expectLater(
        call('save_widget', {
          'connectionId': 'c1',
          'widget': {'type': 'single_value', 'measurement': 'climate'},
        }),
        toolError(isNotEmpty),
      );
      await expectLater(
        call('save_widget', {
          'connectionId': 'c1',
          'widget': {'type': 'radar', 'measurement': 'm', 'field': 'f'},
        }),
        toolError(contains('radar')),
      );
      verifyNever(() => widgets.saveWidget(any()));
      expect(changes, 0);
    });

    test('a new widget needs a known connection', () async {
      await expectLater(
        call('save_widget', {
          'widget': {'type': 'single_value', 'measurement': 'm', 'field': 'f'},
        }),
        toolError(contains('connectionId')),
      );
      await expectLater(
        call('save_widget', {
          'connectionId': 'nope',
          'widget': {'type': 'single_value', 'measurement': 'm', 'field': 'f'},
        }),
        toolError(contains('nope')),
      );
    });

    test('an unknown id is an error', () async {
      await expectLater(
        call('save_widget', {'id': 'nope', 'widget': widget.toJson()}),
        toolError(contains('nope')),
      );
    });

    test('a missing widget object is an error', () async {
      await expectLater(
        call('save_widget', {'connectionId': 'c1'}),
        toolError(contains('widget')),
      );
    });
  });

  test('delete_widget deletes a known widget', () async {
    await call('delete_widget', {'id': 'w1'});
    verify(() => widgets.deleteWidget('w1')).called(1);
    expect(changes, 1);
    await expectLater(
      call('delete_widget', {'id': 'nope'}),
      toolError(contains('nope')),
    );
  });

  test('reorder_widgets passes the ids on', () async {
    await call('reorder_widgets', {
      'ids': ['w1'],
    });
    verify(() => widgets.reorderWidgets(['w1'])).called(1);
    expect(changes, 1);
    await expectLater(call('reorder_widgets'), toolError(contains('ids')));
  });

  group('schema discovery', () {
    test('list_measurements', () async {
      when(() => api.fetchMeasurements(connection: conn, token: 'tok'))
          .thenAnswer((_) async => ['climate', 'power']);
      expect(
        json.decode(await call('list_measurements', {'connectionId': 'c1'})),
        ['climate', 'power'],
      );
    });

    test('list_fields gives names and types', () async {
      when(
        () => api.fetchFieldInfos(
          connection: conn,
          token: 'tok',
          measurement: 'climate',
        ),
      ).thenAnswer(
        (_) async => const [
          InfluxFieldInfo(key: 'co2', type: 'float'),
          InfluxFieldInfo(key: 'state', type: 'string'),
        ],
      );
      expect(
        json.decode(
          await call('list_fields', {
            'connectionId': 'c1',
            'measurement': 'climate',
          }),
        ),
        [
          {'field': 'co2', 'type': 'float', 'numeric': true},
          {'field': 'state', 'type': 'string', 'numeric': false},
        ],
      );
    });

    test('list_tag_keys and list_tag_values', () async {
      when(
        () => api.fetchTagKeys(
          connection: conn,
          token: 'tok',
          measurement: 'climate',
        ),
      ).thenAnswer((_) async => ['room']);
      when(
        () => api.fetchTagValues(
          connection: conn,
          token: 'tok',
          measurement: 'climate',
          tagKey: 'room',
        ),
      ).thenAnswer((_) async => ['office', 'kitchen']);
      expect(
        json.decode(
          await call('list_tag_keys', {
            'connectionId': 'c1',
            'measurement': 'climate',
          }),
        ),
        ['room'],
      );
      expect(
        json.decode(
          await call('list_tag_values', {
            'connectionId': 'c1',
            'measurement': 'climate',
            'tagKey': 'room',
          }),
        ),
        ['office', 'kitchen'],
      );
    });

    test('InfluxDB errors become tool errors', () async {
      when(() => api.fetchMeasurements(connection: conn, token: 'tok'))
          .thenThrow(
            const InfluxAuthException('Authentication failed (HTTP 401)'),
          );
      await expectLater(
        call('list_measurements', {'connectionId': 'c1'}),
        toolError(contains('401')),
      );
    });

    test('a connection without token is an error', () async {
      when(() => connections.getToken('c1')).thenAnswer((_) async => null);
      await expectLater(
        call('list_measurements', {'connectionId': 'c1'}),
        toolError(contains('token')),
      );
    });

    test('missing arguments are errors', () async {
      await expectLater(
        call('list_fields', {'connectionId': 'c1'}),
        toolError(contains('measurement')),
      );
    });
  });

  group('run_query', () {
    test('runs SELECT and SHOW queries and returns the raw JSON', () async {
      when(
        () => api.query(
          connection: conn,
          token: 'tok',
          influxQl: any(named: 'influxQl'),
        ),
      ).thenAnswer(
        (_) async => {
          'results': [
            {'statement_id': 0},
          ],
        },
      );
      final text = await call('run_query', {
        'connectionId': 'c1',
        'query': '  select last(co2) from climate',
      });
      expect(json.decode(text), {
        'results': [
          {'statement_id': 0},
        ],
      });
      await call('run_query', {
        'connectionId': 'c1',
        'query': 'SHOW DATABASES',
      });
    });

    test('refuses anything that could change data', () async {
      for (final q in [
        'DROP MEASUREMENT climate',
        'DELETE FROM climate',
        'SELECT * INTO copy FROM climate',
        'SELECT 1; DROP DATABASE sensors',
        'CREATE DATABASE x',
      ]) {
        await expectLater(
          call('run_query', {'connectionId': 'c1', 'query': q}),
          toolError(contains('read-only')),
          reason: q,
        );
      }
      verifyNever(
        () => api.query(
          connection: any(named: 'connection'),
          token: any(named: 'token'),
          influxQl: any(named: 'influxQl'),
        ),
      );
    });

    test('cuts very long answers', () async {
      when(
        () => api.query(
          connection: conn,
          token: 'tok',
          influxQl: any(named: 'influxQl'),
        ),
      ).thenAnswer((_) async => {'data': 'x' * 100000});
      final text = await call('run_query', {
        'connectionId': 'c1',
        'query': 'SELECT * FROM climate',
      });
      expect(text.length, lessThan(25000));
      expect(text, contains('truncated'));
    });
  });
}
