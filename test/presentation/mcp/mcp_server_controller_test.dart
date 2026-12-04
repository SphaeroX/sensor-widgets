import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/mcp/mcp_access_token_store.dart';
import 'package:sensor_widgets/data/mcp/mcp_http_server.dart';
import 'package:sensor_widgets/data/mcp/mcp_server_core.dart';
import 'package:sensor_widgets/data/platform/screen_awake.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/data/storage/shared_widget_store.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/mcp/mcp_server_controller.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';

class MockTokenStore extends Mock implements McpAccessTokenStore {}

class MockScreenAwake extends Mock implements ScreenAwake {}

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class MockStore extends Mock implements SharedWidgetStore {}

class FakeServer implements McpRunningServer {
  @override
  final int port;
  bool closed = false;

  FakeServer(this.port);

  @override
  Future<void> close() async => closed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const widget = WidgetDefinition(
    id: 'w1',
    type: WidgetType.singleValue,
    title: 'Temp',
    connectionId: 'c1',
    measurement: 'm',
    field: 'f',
  );

  late MockTokenStore tokens;
  late MockScreenAwake screen;
  late MockWidgetRepo widgetRepo;
  late MockConnRepo connRepo;
  late MockStore sharedStore;
  late List<({McpServerCore core, String token, int port})> starts;
  late List<FakeServer> servers;
  late Object? startError;
  late String? lanAddress;
  late ProviderContainer container;

  setUp(() {
    tokens = MockTokenStore();
    screen = MockScreenAwake();
    widgetRepo = MockWidgetRepo();
    connRepo = MockConnRepo();
    sharedStore = MockStore();
    starts = [];
    servers = [];
    startError = null;
    lanAddress = '192.168.178.23';
    var currentToken = 'tok-1';
    when(() => tokens.load()).thenAnswer((_) async => currentToken);
    when(() => tokens.regenerate())
        .thenAnswer((_) async => currentToken = 'tok-2');
    when(() => screen.set(any())).thenAnswer((_) async {});
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => [widget]);
    when(() => connRepo.getConnections()).thenAnswer((_) async => []);
    when(() => sharedStore.notifyWidgetsUpdated()).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        mcpAccessTokenStoreProvider.overrideWithValue(tokens),
        screenAwakeProvider.overrideWithValue(screen),
        lanAddressFinderProvider.overrideWithValue(() async => lanAddress),
        mcpServerStarterProvider.overrideWithValue(({
          required core,
          required token,
          required port,
        }) async {
          if (startError != null) throw startError!;
          starts.add((core: core, token: token, port: port));
          final server = FakeServer(port);
          servers.add(server);
          return server;
        }),
        widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
        connectionRepositoryProvider.overrideWithValue(connRepo),
        sharedWidgetStoreProvider.overrideWithValue(sharedStore),
      ],
    );
  });

  tearDown(() => container.dispose());

  McpServerController controller() =>
      container.read(mcpServerControllerProvider.notifier);
  McpServerState state() => container.read(mcpServerControllerProvider);

  test('is off at first', () {
    expect(state().status, McpServerStatus.off);
  });

  test('start runs the server on the fixed port with the stored token, '
      'shows URL and command and keeps the screen on', () async {
    await controller().start();

    expect(starts.single.token, 'tok-1');
    expect(starts.single.port, McpServerController.defaultPort);
    final s = state();
    expect(s.status, McpServerStatus.running);
    expect(
      s.url,
      'http://192.168.178.23:${McpServerController.defaultPort}/mcp',
    );
    expect(s.token, 'tok-1');
    expect(
      s.claudeCommand,
      'claude mcp add --transport http sensor-widgets '
      'http://192.168.178.23:${McpServerController.defaultPort}/mcp '
      '--header "Authorization: Bearer tok-1"',
    );
    verify(() => screen.set(true)).called(1);
  });

  test('the started server offers the app tools', () async {
    await controller().start();
    final answer = await starts.single.core.handle({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'tools/call',
      'params': {'name': 'list_widgets'},
    });
    final result = answer!['result'] as Map<String, dynamic>;
    expect(result['isError'], isFalse);
    expect('${result['content']}', contains('w1'));
  });

  test('a second start while running does nothing', () async {
    await controller().start();
    await controller().start();
    expect(starts, hasLength(1));
  });

  test('stop closes the server and lets the screen turn off', () async {
    await controller().start();
    await controller().stop();
    expect(servers.single.closed, isTrue);
    expect(state().status, McpServerStatus.off);
    verify(() => screen.set(false)).called(1);
  });

  test('without a network address the server does not start', () async {
    lanAddress = null;
    await controller().start();
    expect(starts, isEmpty);
    expect(state().status, McpServerStatus.failed);
    expect(state().error, McpServerError.noNetwork);
    verifyNever(() => screen.set(true));
  });

  test('a failing bind (port in use) is reported', () async {
    startError = const SocketException('Address already in use');
    await controller().start();
    expect(state().status, McpServerStatus.failed);
    expect(state().error, McpServerError.startFailed);
    expect(state().errorDetails, contains('Address already in use'));
    verifyNever(() => screen.set(true));
  });

  test('leaving the app stops the server', () async {
    await controller().start();
    final binding = TestWidgetsFlutterBinding.instance;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await pumpEventQueue();
    expect(servers.single.closed, isTrue);
    expect(state().status, McpServerStatus.off);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  test('a new token restarts a running server with it', () async {
    await controller().start();
    await controller().regenerateToken();
    expect(servers.first.closed, isTrue);
    expect(starts.map((s) => s.token), ['tok-1', 'tok-2']);
    expect(state().token, 'tok-2');
  });

  test('a new token while off only replaces the token', () async {
    await controller().regenerateToken();
    expect(starts, isEmpty);
    verify(() => tokens.regenerate()).called(1);
  });

  test('disposing the container closes the server', () async {
    await controller().start();
    container.dispose();
    await pumpEventQueue();
    expect(servers.single.closed, isTrue);
    container = ProviderContainer();
  });
}
