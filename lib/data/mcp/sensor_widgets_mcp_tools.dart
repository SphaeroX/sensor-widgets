import 'dart:convert';

import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/mcp/mcp_server_core.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/domain/errors/influx_exception.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/domain/widget_code/widget_code_codec.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';

/// Answers longer than this are cut so they do not flood the model's context.
const int _maxAnswerChars = 20000;

/// Instructions sent to the client in `initialize`.
const String sensorWidgetsMcpInstructions =
    'This server runs inside the Sensor Widgets app on the user\'s phone and '
    'manages the home-screen widgets that show InfluxDB readings. Call '
    'get_widget_format before writing a widget. Use list_connections, '
    'list_measurements, list_fields and list_tag_values to find real '
    'measurement, field and tag names; never invent them. save_widget '
    'replaces a whole widget, so for a change read it with list_widgets '
    'first and send it back complete. Connections and their API tokens are '
    'managed in the app only.';

/// The tools of the local MCP server. Reads and writes go through the same
/// repositories as the app's screens; [onDataChanged] runs after every write
/// so the app and the home-screen widgets show the change.
List<McpTool> buildSensorWidgetsMcpTools({
  required ConnectionRepository connections,
  required WidgetDefinitionRepository widgets,
  required InfluxApiClient api,
  required AppLocalizations l10n,
  required String formatReference,
  required String Function() newWidgetId,
  required Future<void> Function() onDataChanged,
}) {
  Future<InfluxConnection> connectionOf(String id) async {
    final all = await connections.getConnections();
    for (final c in all) {
      if (c.id == id) return c;
    }
    throw McpToolException(
      'Unknown connectionId "$id". Known: ${all.map((c) => c.id).join(', ')}',
    );
  }

  Future<WidgetDefinition> widgetOf(String id) async {
    for (final w in await widgets.getWidgets()) {
      if (w.id == id) return w;
    }
    throw McpToolException('Unknown widget id "$id".');
  }

  Future<T> withInflux<T>(
    Map<String, dynamic> args,
    Future<T> Function(InfluxConnection connection, String token) run,
  ) async {
    final connection = await connectionOf(_string(args, 'connectionId'));
    final token = await connections.getToken(connection.id);
    if (token == null || token.isEmpty) {
      throw McpToolException(
        'Connection "${connection.id}" has no API token. Add it in the app.',
      );
    }
    try {
      return await run(connection, token);
    } on InfluxException catch (e) {
      throw McpToolException('InfluxDB error: $e');
    }
  }

  const connectionArg = {
    'type': 'string',
    'description': 'Connection id from list_connections.',
  };
  const measurementArg = {'type': 'string', 'description': 'Measurement name.'};

  return [
    McpTool(
      name: 'get_widget_format',
      description:
          'Reference of the widget JSON format and the formula language. '
          'Read it before creating or changing a widget.',
      inputSchema: _schema(),
      run: (_) async => formatReference,
    ),
    McpTool(
      name: 'list_connections',
      description:
          'Lists the InfluxDB connections configured in the app (without '
          'tokens).',
      inputSchema: _schema(),
      run: (_) async {
        final all = await connections.getConnections();
        return _encode([
          for (final c in all)
            {...c.toJson(), 'hasToken': await connections.hasToken(c.id)},
        ]);
      },
    ),
    McpTool(
      name: 'list_widgets',
      description:
          'Lists all widgets in dashboard order as complete JSON definitions '
          '(with id and connectionId).',
      inputSchema: _schema(),
      run: (_) async =>
          _encode([for (final w in await widgets.getWidgets()) w.toJson()]),
    ),
    McpTool(
      name: 'save_widget',
      description:
          'Creates a widget, or replaces an existing one when "id" is given. '
          'The widget is validated like the app\'s code editor. A new widget '
          'needs "connectionId" and a "measurement". Replacing is complete: '
          'keys missing in "widget" are removed.',
      inputSchema: _schema(
        properties: {
          'id': {
            'type': 'string',
            'description': 'Id of the widget to replace; omit to create one.',
          },
          'connectionId': {
            'type': 'string',
            'description':
                'Connection of the widget. Required for a new widget; for an '
                'existing one it moves the widget.',
          },
          'widget': {
            'type': 'object',
            'description': 'The widget JSON as described by get_widget_format.',
          },
        },
        required: ['widget'],
      ),
      run: (args) async {
        final code = switch (args['widget']) {
          final Map<String, dynamic> map => json.encode(map),
          final String text when text.trim().isNotEmpty => text,
          _ => throw const McpToolException('"widget" (object) is required.'),
        };
        final id = _optionalString(args, 'id');
        final connectionId = _optionalString(args, 'connectionId');

        WidgetDefinition base;
        if (id != null) {
          base = await widgetOf(id);
        } else {
          if (connectionId == null) {
            throw const McpToolException(
              '"connectionId" is required for a new widget.',
            );
          }
          base = WidgetDefinition(
            id: newWidgetId(),
            type: WidgetType.singleValue,
            title: '',
            connectionId: connectionId,
            measurement: '',
          );
        }
        if (connectionId != null) {
          await connectionOf(connectionId);
          base = WidgetDefinition.fromJson({
            ...base.toJson(),
            'connectionId': connectionId,
          });
        }

        final result = WidgetCodeCodec.decode(code, base: base, l10n: l10n);
        if (!result.ok) {
          throw McpToolException(
            'Widget not saved:\n- ${result.errors.join('\n- ')}',
          );
        }
        final saved = result.definition!;
        await widgets.saveWidget(saved);
        await onDataChanged();
        return 'Saved widget "${saved.id}".\n${_encode(saved.toJson())}';
      },
    ),
    McpTool(
      name: 'delete_widget',
      description: 'Deletes a widget.',
      inputSchema: _schema(
        properties: {
          'id': {'type': 'string'},
        },
        required: ['id'],
      ),
      run: (args) async {
        final id = _string(args, 'id');
        await widgetOf(id);
        await widgets.deleteWidget(id);
        await onDataChanged();
        return 'Deleted widget "$id".';
      },
    ),
    McpTool(
      name: 'reorder_widgets',
      description:
          'Sets the dashboard order. Widgets not listed keep their relative '
          'order after the listed ones.',
      inputSchema: _schema(
        properties: {
          'ids': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
        required: ['ids'],
      ),
      run: (args) async {
        final ids = args['ids'];
        if (ids is! List || ids.any((e) => e is! String)) {
          throw const McpToolException('"ids" (list of strings) is required.');
        }
        await widgets.reorderWidgets(ids.cast<String>());
        await onDataChanged();
        return 'Order saved.';
      },
    ),
    McpTool(
      name: 'list_measurements',
      description: 'Lists the measurements of a connection\'s database.',
      inputSchema: _schema(
        properties: {'connectionId': connectionArg},
        required: ['connectionId'],
      ),
      run: (args) => withInflux(
        args,
        (c, t) async =>
            _encode(await api.fetchMeasurements(connection: c, token: t)),
      ),
    ),
    McpTool(
      name: 'list_fields',
      description:
          'Lists the fields of a measurement with their type. Only numeric '
          'fields can be shown by widgets.',
      inputSchema: _schema(
        properties: {
          'connectionId': connectionArg,
          'measurement': measurementArg,
        },
        required: ['connectionId', 'measurement'],
      ),
      run: (args) async {
        final measurement = _string(args, 'measurement');
        return await withInflux(args, (c, t) async {
          final infos = await api.fetchFieldInfos(
            connection: c,
            token: t,
            measurement: measurement,
          );
          return _encode([
            for (final f in infos)
              {'field': f.key, 'type': f.type, 'numeric': f.isNumeric},
          ]);
        });
      },
    ),
    McpTool(
      name: 'list_tag_keys',
      description: 'Lists the tag keys of a measurement.',
      inputSchema: _schema(
        properties: {
          'connectionId': connectionArg,
          'measurement': measurementArg,
        },
        required: ['connectionId', 'measurement'],
      ),
      run: (args) async {
        final measurement = _string(args, 'measurement');
        return await withInflux(
          args,
          (c, t) async => _encode(
            await api.fetchTagKeys(
              connection: c,
              token: t,
              measurement: measurement,
            ),
          ),
        );
      },
    ),
    McpTool(
      name: 'list_tag_values',
      description: 'Lists the values of one tag key of a measurement.',
      inputSchema: _schema(
        properties: {
          'connectionId': connectionArg,
          'measurement': measurementArg,
          'tagKey': {'type': 'string'},
        },
        required: ['connectionId', 'measurement', 'tagKey'],
      ),
      run: (args) async {
        final measurement = _string(args, 'measurement');
        final tagKey = _string(args, 'tagKey');
        return await withInflux(
          args,
          (c, t) async => _encode(
            await api.fetchTagValues(
              connection: c,
              token: t,
              measurement: measurement,
              tagKey: tagKey,
            ),
          ),
        );
      },
    ),
    McpTool(
      name: 'run_query',
      description:
          'Runs one read-only InfluxQL statement (SELECT or SHOW) and returns '
          'the raw JSON answer, e.g. to check that a widget\'s field has '
          'recent values. Long answers are truncated; use LIMIT.',
      inputSchema: _schema(
        properties: {
          'connectionId': connectionArg,
          'query': {'type': 'string', 'description': 'InfluxQL statement.'},
        },
        required: ['connectionId', 'query'],
      ),
      run: (args) async {
        final query = _string(args, 'query').trim();
        if (!_isReadOnly(query)) {
          throw const McpToolException(
            'Only one read-only statement (SELECT or SHOW, without INTO) is '
            'allowed.',
          );
        }
        return await withInflux(
          args,
          (c, t) async => _encode(
            await api.query(connection: c, token: t, influxQl: query),
          ),
        );
      },
    ),
  ];
}

bool _isReadOnly(String query) {
  if (query.contains(';')) return false;
  final upper = query.toUpperCase();
  if (!upper.startsWith('SELECT ') && !upper.startsWith('SHOW ')) return false;
  return !RegExp(r'\bINTO\b').hasMatch(upper);
}

Map<String, dynamic> _schema({
  Map<String, dynamic> properties = const {},
  List<String> required = const [],
}) => {
  'type': 'object',
  'properties': properties,
  if (required.isNotEmpty) 'required': required,
};

String _string(Map<String, dynamic> args, String key) {
  final value = _optionalString(args, key);
  if (value == null) throw McpToolException('"$key" (string) is required.');
  return value;
}

String? _optionalString(Map<String, dynamic> args, String key) {
  final value = args[key];
  return value is String && value.trim().isNotEmpty ? value.trim() : null;
}

String _encode(Object? value) {
  final text = const JsonEncoder.withIndent('  ').convert(value);
  if (text.length <= _maxAnswerChars) return text;
  return '${text.substring(0, _maxAnswerChars)}\n… (truncated, '
      '${text.length} characters in total)';
}
