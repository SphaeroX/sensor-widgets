import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/backup/backup_service.dart';
import 'package:sensor_widgets/data/influx/influx_api_client.dart';
import 'package:sensor_widgets/data/platform/backup_file_gateway.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/data/storage/shared_widget_store.dart';
import 'package:sensor_widgets/domain/backup/app_backup.dart';
import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/controllers/connections_controller.dart';
import 'package:sensor_widgets/presentation/controllers/widgets_controller.dart';
import 'package:sensor_widgets/presentation/providers/backup_providers.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/settings/settings_screen.dart';

class MockBackupService extends Mock implements BackupService {}

class MockGateway extends Mock implements BackupFileGateway {}

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockApi extends Mock implements InfluxApiClient {}

class MockStore extends Mock implements SharedWidgetStore {}

void main() {
  const conn = InfluxConnection(
    id: 'c',
    name: 'Home',
    url: 'http://h:8086',
    database: 'db',
  );
  const widget = WidgetDefinition(
    id: 'w',
    type: WidgetType.singleValue,
    title: 'Temp',
    connectionId: 'c',
    measurement: 'm',
    field: 'f',
  );
  final backup = AppBackup(
    createdAt: DateTime.utc(2026, 12, 2),
    connections: const [BackupConnection(connection: conn, token: 't')],
    widgets: const [widget],
  );

  late MockBackupService service;
  late MockGateway gateway;
  late MockStore store;

  setUpAll(() => registerFallbackValue(backup));

  setUp(() {
    service = MockBackupService();
    gateway = MockGateway();
    store = MockStore();
    when(() => store.notifyWidgetsUpdated()).thenAnswer((_) async {});
  });

  late MockWidgetRepo widgetRepo;
  late MockConnRepo connRepo;

  Future<void> pump(WidgetTester tester) async {
    widgetRepo = MockWidgetRepo();
    connRepo = MockConnRepo();
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => []);
    when(() => connRepo.getConnections()).thenAnswer((_) async => []);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupServiceProvider.overrideWithValue(service),
          backupFileGatewayProvider.overrideWithValue(gateway),
          widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
          connectionRepositoryProvider.overrideWithValue(connRepo),
          influxApiClientProvider.overrideWithValue(MockApi()),
          sharedWidgetStoreProvider.overrideWithValue(store),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows both backup actions and the token hint', (tester) async {
    await pump(tester);
    expect(find.text('Einstellungen'), findsOneWidget);
    expect(find.byKey(const Key('backup_export_tile')), findsOneWidget);
    expect(find.byKey(const Key('backup_import_tile')), findsOneWidget);
    expect(find.textContaining('Tokens'), findsWidgets);
  });

  testWidgets('export saves the encoded backup under its file name', (
    tester,
  ) async {
    when(() => service.create()).thenAnswer((_) async => backup);
    when(
      () => gateway.save(
        fileName: any(named: 'fileName'),
        content: any(named: 'content'),
      ),
    ).thenAnswer((_) async => true);

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_export_tile')));
    await tester.pumpAndSettle();

    final captured = verify(
      () => gateway.save(
        fileName: captureAny(named: 'fileName'),
        content: captureAny(named: 'content'),
      ),
    ).captured;
    expect(captured[0], 'sensor-widgets-backup-2026-12-02.json');
    final decoded = AppBackup.decode(captured[1] as String);
    expect(decoded.connections.single.token, 't');
    expect(find.text('Backup gespeichert'), findsOneWidget);
  });

  testWidgets('cancelled export shows no message', (tester) async {
    when(() => service.create()).thenAnswer((_) async => backup);
    when(
      () => gateway.save(
        fileName: any(named: 'fileName'),
        content: any(named: 'content'),
      ),
    ).thenAnswer((_) async => false);

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_export_tile')));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('import asks for confirmation, then restores the backup', (
    tester,
  ) async {
    when(() => gateway.pick()).thenAnswer((_) async => backup.encode());
    when(() => service.restore(any())).thenAnswer((_) async {});

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_import_tile')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('1 Verbindung'), findsOneWidget);
    expect(find.textContaining('1 Widget'), findsOneWidget);
    verifyNever(() => service.restore(any()));

    await tester.tap(find.byKey(const Key('backup_import_confirm_btn')));
    await tester.pumpAndSettle();

    final restored =
        verify(() => service.restore(captureAny())).captured.single
            as AppBackup;
    expect(restored.widgets.single.id, 'w');
    verify(() => store.notifyWidgetsUpdated()).called(1);
    expect(find.text('Backup geladen'), findsOneWidget);
  });

  testWidgets('after a restore the app state shows the restored data', (
    tester,
  ) async {
    when(() => gateway.pick()).thenAnswer((_) async => backup.encode());
    await pump(tester);
    when(() => service.restore(any())).thenAnswer((_) async {
      when(() => widgetRepo.getWidgets()).thenAnswer((_) async => [widget]);
      when(() => connRepo.getConnections()).thenAnswer((_) async => [conn]);
    });
    when(() => connRepo.getToken(any())).thenAnswer((_) async => null);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    // Screens elsewhere in the app keep these providers alive.
    container.listen(widgetsControllerProvider, (_, _) {});
    container.listen(connectionsControllerProvider, (_, _) {});
    await container.read(widgetsControllerProvider.future);
    await container.read(connectionsControllerProvider.future);

    await tester.tap(find.byKey(const Key('backup_import_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup_import_confirm_btn')));
    await tester.pumpAndSettle();

    expect(container.read(widgetsControllerProvider).value?.single.id, 'w');
    expect(container.read(connectionsControllerProvider).value, [conn]);
  });

  testWidgets('cancelling the confirmation keeps the current data', (
    tester,
  ) async {
    when(() => gateway.pick()).thenAnswer((_) async => backup.encode());

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_import_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    verifyNever(() => service.restore(any()));
  });

  testWidgets('an invalid file shows an error and restores nothing', (
    tester,
  ) async {
    when(() => gateway.pick()).thenAnswer((_) async => '{"hello": 1}');

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_import_tile')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('kein Backup'), findsOneWidget);
    verifyNever(() => service.restore(any()));
  });

  testWidgets('no file picked does nothing', (tester) async {
    when(() => gateway.pick()).thenAnswer((_) async => null);

    await pump(tester);
    await tester.tap(find.byKey(const Key('backup_import_tile')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });
}
