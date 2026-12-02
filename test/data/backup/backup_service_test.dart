import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/backup/backup_service.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/domain/backup/app_backup.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

void main() {
  const connA = InfluxConnection(
    id: 'a',
    name: 'A',
    url: 'http://a.local:8086',
    database: 'db',
  );
  const connB = InfluxConnection(
    id: 'b',
    name: 'B',
    url: 'https://b.example.com',
    database: 'db2',
  );
  const widget = WidgetDefinition(
    id: 'w-1',
    type: WidgetType.singleValue,
    title: 'Temp',
    connectionId: 'a',
    measurement: 'climate',
    field: 'temperature',
  );

  late MockConnRepo connRepo;
  late MockWidgetRepo widgetRepo;
  late BackupService service;

  setUpAll(() {
    registerFallbackValue(connA);
    registerFallbackValue(<WidgetDefinition>[]);
  });

  setUp(() {
    connRepo = MockConnRepo();
    widgetRepo = MockWidgetRepo();
    service = BackupService(
      connections: connRepo,
      widgets: widgetRepo,
      clock: () => DateTime.utc(2026, 12, 2),
    );
  });

  test(
    'create collects connections with their tokens and all widgets',
    () async {
      when(() => connRepo.getConnections())
          .thenAnswer((_) async => [connA, connB]);
      when(() => connRepo.getToken('a')).thenAnswer((_) async => 'token-a');
      when(() => connRepo.getToken('b')).thenAnswer((_) async => null);
      when(() => widgetRepo.getWidgets()).thenAnswer((_) async => [widget]);

      final backup = await service.create();

      expect(backup.createdAt, DateTime.utc(2026, 12, 2));
      expect(backup.connections.map((c) => c.connection), [connA, connB]);
      expect(backup.connections.map((c) => c.token), ['token-a', null]);
      expect(backup.widgets.single.id, 'w-1');
    },
  );

  test('restore replaces connections and widgets with the backup', () async {
    const old = InfluxConnection(
      id: 'old',
      name: 'Old',
      url: 'http://old:8086',
      database: 'x',
    );
    when(() => connRepo.getConnections()).thenAnswer((_) async => [old, connA]);
    when(() => connRepo.deleteConnection(any())).thenAnswer((_) async {});
    when(() => connRepo.saveConnection(any(), token: any(named: 'token')))
        .thenAnswer((_) async {});
    when(() => widgetRepo.replaceAll(any())).thenAnswer((_) async {});

    final backup = AppBackup(
      createdAt: DateTime.utc(2026, 12, 1),
      connections: const [
        BackupConnection(connection: connA, token: 'token-a'),
        BackupConnection(connection: connB),
      ],
      widgets: const [widget],
    );

    await service.restore(backup);

    verify(() => connRepo.deleteConnection('old')).called(1);
    verifyNever(() => connRepo.deleteConnection('a'));
    verify(() => connRepo.saveConnection(connA, token: 'token-a')).called(1);
    verify(() => connRepo.saveConnection(connB, token: null)).called(1);
    final saved =
        verify(() => widgetRepo.replaceAll(captureAny())).captured.single
            as List<WidgetDefinition>;
    expect(saved.single.id, 'w-1');
  });
}
