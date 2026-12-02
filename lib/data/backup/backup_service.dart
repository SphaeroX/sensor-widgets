import 'package:sensor_widgets/data/repositories/connection_repository.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/domain/backup/app_backup.dart';

/// Creates a backup of all app data and restores one.
class BackupService {
  final ConnectionRepository _connections;
  final WidgetDefinitionRepository _widgets;
  final DateTime Function() _clock;

  BackupService({
    required this._connections,
    required this._widgets,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  Future<AppBackup> create() async {
    final connections = await _connections.getConnections();
    final entries = <BackupConnection>[];
    for (final c in connections) {
      final token = await _connections.getToken(c.id);
      entries.add(
        BackupConnection(
          connection: c,
          token: token == null || token.isEmpty ? null : token,
        ),
      );
    }
    return AppBackup(
      createdAt: _clock(),
      connections: entries,
      widgets: await _widgets.getWidgets(),
    );
  }

  /// Replaces all connections and widgets with those of [backup].
  Future<void> restore(AppBackup backup) async {
    final keep = {for (final c in backup.connections) c.connection.id};
    for (final existing in await _connections.getConnections()) {
      if (!keep.contains(existing.id)) {
        await _connections.deleteConnection(existing.id);
      }
    }
    for (final c in backup.connections) {
      await _connections.saveConnection(c.connection, token: c.token);
    }
    await _widgets.replaceAll(backup.widgets);
  }
}
