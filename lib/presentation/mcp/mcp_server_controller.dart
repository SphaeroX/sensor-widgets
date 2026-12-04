import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/data/mcp/lan_address.dart';
import 'package:sensor_widgets/data/mcp/mcp_access_token_store.dart';
import 'package:sensor_widgets/data/mcp/mcp_http_server.dart';
import 'package:sensor_widgets/data/mcp/mcp_server_core.dart';
import 'package:sensor_widgets/data/mcp/sensor_widgets_mcp_tools.dart';
import 'package:sensor_widgets/data/platform/screen_awake.dart';
import 'package:sensor_widgets/presentation/controllers/connections_controller.dart';
import 'package:sensor_widgets/presentation/controllers/widgets_controller.dart';
import 'package:sensor_widgets/presentation/help/formula_llm_prompt.dart';
import 'package:sensor_widgets/presentation/providers/l10n_provider.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';

typedef McpServerStarter = Future<McpRunningServer> Function({
  required McpServerCore core,
  required String token,
  required int port,
});

final mcpAccessTokenStoreProvider = Provider<McpAccessTokenStore>(
  (ref) => McpAccessTokenStore(),
);

final screenAwakeProvider = Provider<ScreenAwake>((ref) => ScreenAwake());

final lanAddressFinderProvider = Provider<Future<String?> Function()>(
  (ref) => findLanAddress,
);

final mcpServerStarterProvider = Provider<McpServerStarter>(
  (ref) =>
      ({required core, required token, required port}) =>
          McpHttpServer.start(core: core, token: token, port: port),
);

final mcpServerControllerProvider =
    NotifierProvider<McpServerController, McpServerState>(
      McpServerController.new,
    );

enum McpServerStatus { off, starting, running, failed }

enum McpServerError { noNetwork, startFailed }

class McpServerState {
  final McpServerStatus status;
  final String? url;
  final String? token;
  final McpServerError? error;
  final String? errorDetails;

  const McpServerState._(
    this.status, {
    this.url,
    this.token,
    this.error,
    this.errorDetails,
  });

  const McpServerState.off() : this._(McpServerStatus.off);

  const McpServerState.starting() : this._(McpServerStatus.starting);

  const McpServerState.running({required String url, required String token})
    : this._(McpServerStatus.running, url: url, token: token);

  const McpServerState.failed(McpServerError error, [String? details])
    : this._(McpServerStatus.failed, error: error, errorDetails: details);

  /// Command that registers the server in Claude Code.
  String? get claudeCommand => url == null || token == null
      ? null
      : 'claude mcp add --transport http sensor-widgets $url '
            '--header "Authorization: Bearer $token"';
}

/// Runs the local MCP server while the user wants it and the app is in the
/// foreground. Leaving the app (or locking the screen) stops it; while it
/// runs the screen is kept on so that does not happen by accident.
class McpServerController extends Notifier<McpServerState> {
  static const int defaultPort = 8765;
  static const String _serverName = 'sensor-widgets';
  static const String _serverVersion = '1';

  McpRunningServer? _server;

  /// Increases with every start and stop, so a start that finishes after a
  /// stop closes its server again.
  int _generation = 0;

  @override
  McpServerState build() {
    final screen = ref.read(screenAwakeProvider);
    final lifecycle = AppLifecycleListener(
      onStateChange: (s) {
        if (s == AppLifecycleState.paused || s == AppLifecycleState.detached) {
          stop();
        }
      },
    );
    ref.onDispose(() {
      lifecycle.dispose();
      _generation++;
      final server = _server;
      _server = null;
      if (server != null) {
        server.close();
        screen.set(false);
      }
    });
    return const McpServerState.off();
  }

  Future<void> start() async {
    if (state.status == McpServerStatus.running ||
        state.status == McpServerStatus.starting) {
      return;
    }
    final generation = ++_generation;
    state = const McpServerState.starting();

    final address = await ref.read(lanAddressFinderProvider)();
    if (generation != _generation) return;
    if (address == null) {
      state = const McpServerState.failed(McpServerError.noNetwork);
      return;
    }
    final token = await ref.read(mcpAccessTokenStoreProvider).load();
    if (generation != _generation) return;

    final McpRunningServer server;
    try {
      server = await ref.read(mcpServerStarterProvider)(
        core: _buildCore(),
        token: token,
        port: defaultPort,
      );
    } catch (e) {
      if (generation == _generation) {
        state = McpServerState.failed(McpServerError.startFailed, '$e');
      }
      return;
    }
    if (generation != _generation) {
      await server.close();
      return;
    }
    _server = server;
    await ref.read(screenAwakeProvider).set(true);
    state = McpServerState.running(
      url: 'http://$address:${server.port}/mcp',
      token: token,
    );
  }

  Future<void> stop() async {
    _generation++;
    final server = _server;
    _server = null;
    state = const McpServerState.off();
    if (server != null) {
      await server.close();
      await ref.read(screenAwakeProvider).set(false);
    }
  }

  /// Replaces the access token; clients must be set up again.
  Future<void> regenerateToken() async {
    final wasRunning = state.status == McpServerStatus.running;
    if (wasRunning) await stop();
    await ref.read(mcpAccessTokenStoreProvider).regenerate();
    if (wasRunning) await start();
  }

  McpServerCore _buildCore() {
    final l10n = ref.read(appLocalizationsProvider);
    return McpServerCore(
      serverName: _serverName,
      serverVersion: _serverVersion,
      instructions: sensorWidgetsMcpInstructions,
      tools: buildSensorWidgetsMcpTools(
        connections: ref.read(connectionRepositoryProvider),
        widgets: ref.read(widgetDefinitionRepositoryProvider),
        api: ref.read(influxApiClientProvider),
        l10n: l10n,
        formatReference: buildWidgetFormatReference(l10n),
        newWidgetId: _newWidgetId,
        onDataChanged: _refreshApp,
      ),
    );
  }

  static String _newWidgetId() {
    final suffix = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'widget_${DateTime.now().millisecondsSinceEpoch}_$suffix';
  }

  /// Same refresh as after a backup restore: screens reload their lists and
  /// the home-screen widgets redraw.
  Future<void> _refreshApp() async {
    ref.invalidate(connectionsListProvider);
    ref.invalidate(connectionsControllerProvider);
    ref.invalidate(widgetDefinitionsListProvider);
    ref.invalidate(widgetsControllerProvider);
    ref.invalidate(dashboardPreviewProvider);
    try {
      await ref.read(widgetsControllerProvider.future);
      await ref.read(widgetsControllerProvider.notifier).triggerNativeRefresh();
    } catch (_) {
      // The change is saved; a failed redraw shows up on the next refresh.
    }
  }
}
