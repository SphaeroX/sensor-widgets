import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/data/mcp/mcp_access_token_store.dart';
import 'package:sensor_widgets/data/mcp/mcp_http_server.dart';
import 'package:sensor_widgets/data/platform/screen_awake.dart';
import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/mcp/mcp_server_controller.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/settings/settings_screen.dart';

class MockTokenStore extends Mock implements McpAccessTokenStore {}

class MockScreenAwake extends Mock implements ScreenAwake {}

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class MockConnRepo extends Mock implements ConnectionRepository {}

class FakeServer implements McpRunningServer {
  @override
  int get port => 8765;
  bool closed = false;

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late MockTokenStore tokens;
  late MockScreenAwake screen;
  late String? lanAddress;
  late List<FakeServer> servers;
  late List<String> clipboard;

  setUp(() {
    tokens = MockTokenStore();
    screen = MockScreenAwake();
    lanAddress = '192.168.1.50';
    servers = [];
    clipboard = [];
    when(() => tokens.load()).thenAnswer((_) async => 'tok-1');
    when(() => tokens.regenerate()).thenAnswer((_) async => 'tok-2');
    when(() => screen.set(any())).thenAnswer((_) async {});
  });

  Future<void> pump(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final widgetRepo = MockWidgetRepo();
    final connRepo = MockConnRepo();
    when(() => widgetRepo.getWidgets()).thenAnswer((_) async => []);
    when(() => connRepo.getConnections()).thenAnswer((_) async => []);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mcpAccessTokenStoreProvider.overrideWithValue(tokens),
          screenAwakeProvider.overrideWithValue(screen),
          lanAddressFinderProvider.overrideWithValue(() async => lanAddress),
          mcpServerStarterProvider.overrideWithValue(({
            required core,
            required token,
            required port,
          }) async {
            final server = FakeServer();
            servers.add(server);
            return server;
          }),
          widgetDefinitionRepositoryProvider.overrideWithValue(widgetRepo),
          connectionRepositoryProvider.overrideWithValue(connRepo),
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

  Finder switchTile() => find.byKey(const Key('mcp_server_switch'));

  testWidgets('offers the local MCP server, off by default', (tester) async {
    await pump(tester);
    expect(find.text('Claude & KI-Assistenten (MCP)'), findsOneWidget);
    expect(switchTile(), findsOneWidget);
    expect(tester.widget<SwitchListTile>(switchTile()).value, isFalse);
    expect(find.byKey(const Key('mcp_copy_command_tile')), findsNothing);
  });

  testWidgets('switching on shows the address and copies the Claude Code '
      'command and the token', (tester) async {
    await pump(tester);
    await tester.tap(switchTile());
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(switchTile()).value, isTrue);
    expect(find.text('http://192.168.1.50:8765/mcp'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('mcp_copy_command_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mcp_copy_command_tile')));
    await tester.pumpAndSettle();
    expect(clipboard.last, contains('claude mcp add --transport http'));
    expect(clipboard.last, contains('Bearer tok-1'));
    expect(find.text('In die Zwischenablage kopiert'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('mcp_copy_token_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mcp_copy_token_tile')));
    await tester.pumpAndSettle();
    expect(clipboard.last, 'tok-1');
  });

  testWidgets('switching off stops the server', (tester) async {
    await pump(tester);
    await tester.tap(switchTile());
    await tester.pumpAndSettle();
    await tester.tap(switchTile());
    await tester.pumpAndSettle();

    expect(servers.single.closed, isTrue);
    expect(tester.widget<SwitchListTile>(switchTile()).value, isFalse);
    expect(find.text('http://192.168.1.50:8765/mcp'), findsNothing);
  });

  testWidgets('a new token needs confirmation', (tester) async {
    await pump(tester);
    await tester.tap(switchTile());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('mcp_new_token_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mcp_new_token_tile')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    verifyNever(() => tokens.regenerate());

    await tester.tap(find.byKey(const Key('mcp_new_token_confirm_btn')));
    await tester.pumpAndSettle();
    verify(() => tokens.regenerate()).called(1);
  });

  testWidgets('without Wi-Fi it explains why it cannot start', (tester) async {
    lanAddress = null;
    await pump(tester);
    await tester.tap(switchTile());
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(switchTile()).value, isFalse);
    expect(find.textContaining('WLAN'), findsWidgets);
    expect(find.byKey(const Key('mcp_error_text')), findsOneWidget);
  });

  testWidgets('is not offered on iOS', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await pump(tester);
      expect(switchTile(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
