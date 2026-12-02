import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/domain/backup/app_backup.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';

void main() {
  const conn = InfluxConnection(
    id: 'conn-1',
    name: 'Home',
    url: 'http://192.168.1.10:8086',
    database: 'sensors',
  );
  const widget = WidgetDefinition(
    id: 'w-1',
    type: WidgetType.singleValue,
    title: 'Temp',
    connectionId: 'conn-1',
    measurement: 'climate',
    field: 'temperature',
  );

  AppBackup sample({String? token = 'test-token'}) => AppBackup(
    createdAt: DateTime.utc(2026, 12, 2, 10, 30),
    connections: [BackupConnection(connection: conn, token: token)],
    widgets: const [widget],
  );

  group('AppBackup.encode', () {
    test(
      'writes format marker, version, connections with token and widgets',
      () {
        final map = json.decode(sample().encode()) as Map<String, dynamic>;

        expect(map['format'], AppBackup.formatId);
        expect(map['version'], AppBackup.currentVersion);
        expect(map['createdAt'], '2026-12-02T10:30:00.000Z');
        final connections = map['connections'] as List<dynamic>;
        expect(connections, hasLength(1));
        expect(connections.first['id'], 'conn-1');
        expect(connections.first['token'], 'test-token');
        final widgets = map['widgets'] as List<dynamic>;
        expect(widgets.single, widget.toJson());
      },
    );

    test('omits the token key when a connection has no token', () {
      final map = json.decode(sample(token: null).encode()) as Map;
      final connection = (map['connections'] as List).single as Map;
      expect(connection.containsKey('token'), isFalse);
    });
  });

  group('AppBackup.decode', () {
    test('round-trips an encoded backup', () {
      final decoded = AppBackup.decode(sample().encode());

      expect(decoded.createdAt, DateTime.utc(2026, 12, 2, 10, 30));
      expect(decoded.connections.single.connection, conn);
      expect(decoded.connections.single.token, 'test-token');
      expect(decoded.widgets.map((w) => w.toJson()).toList(), [
        widget.toJson(),
      ]);
    });

    test('treats an empty token as missing', () {
      final map = json.decode(sample().encode()) as Map<String, dynamic>;
      (map['connections'] as List).first['token'] = '';
      final decoded = AppBackup.decode(json.encode(map));
      expect(decoded.connections.single.token, isNull);
    });

    test('rejects text that is not JSON', () {
      expect(
        () => AppBackup.decode('not json'),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.kind,
            'kind',
            BackupErrorKind.notABackup,
          ),
        ),
      );
    });

    test('rejects JSON without the backup format marker', () {
      expect(
        () => AppBackup.decode('{"widgets": []}'),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.kind,
            'kind',
            BackupErrorKind.notABackup,
          ),
        ),
      );
    });

    test('rejects a backup from a newer app version', () {
      final map = json.decode(sample().encode()) as Map<String, dynamic>;
      map['version'] = AppBackup.currentVersion + 1;
      expect(
        () => AppBackup.decode(json.encode(map)),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.kind,
            'kind',
            BackupErrorKind.unsupportedVersion,
          ),
        ),
      );
    });

    test('rejects a backup with broken entries', () {
      final map = json.decode(sample().encode()) as Map<String, dynamic>;
      (map['connections'] as List).first.remove('url');
      expect(
        () => AppBackup.decode(json.encode(map)),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.kind,
            'kind',
            BackupErrorKind.invalidContent,
          ),
        ),
      );
    });
  });

  test('fileName uses the date of the backup', () {
    expect(sample().fileName, 'sensor-widgets-backup-2026-12-02.json');
  });
}
