import 'dart:convert';

import 'package:sensor_widgets/domain/models/influx_connection.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';

/// Why a backup file could not be read.
enum BackupErrorKind {
  /// Not JSON, or JSON without the backup format marker.
  notABackup,

  /// Written by a newer app version with a format this app does not know.
  unsupportedVersion,

  /// The marker is right, but connections or widgets are broken.
  invalidContent,
}

class BackupFormatException implements Exception {
  final BackupErrorKind kind;
  final String? details;

  const BackupFormatException(this.kind, [this.details]);

  @override
  String toString() =>
      'BackupFormatException($kind${details == null ? '' : ': $details'})';
}

/// A connection in a backup, together with its API token.
class BackupConnection {
  final InfluxConnection connection;

  /// Null when the connection has no token.
  final String? token;

  const BackupConnection({required this.connection, this.token});
}

/// Everything the app stores: connections (with tokens) and widgets.
///
/// The file is plain JSON, so it contains the tokens in clear text and must
/// be kept private.
class AppBackup {
  static const String formatId = 'sensor-widgets-backup';
  static const int currentVersion = 1;

  final DateTime createdAt;
  final List<BackupConnection> connections;
  final List<WidgetDefinition> widgets;

  const AppBackup({
    required this.createdAt,
    required this.connections,
    required this.widgets,
  });

  /// Suggested file name, e.g. `sensor-widgets-backup-2026-12-02.json`.
  String get fileName {
    String two(int v) => v.toString().padLeft(2, '0');
    final d = createdAt;
    return 'sensor-widgets-backup-${d.year}-${two(d.month)}-${two(d.day)}.json';
  }

  String encode() {
    final map = <String, dynamic>{
      'format': formatId,
      'version': currentVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'connections': [
        for (final c in connections)
          {
            ...c.connection.toJson(),
            if (c.token != null && c.token!.isNotEmpty) 'token': c.token,
          },
      ],
      'widgets': [for (final w in widgets) w.toJson()],
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static AppBackup decode(String text) {
    final Object? root;
    try {
      root = json.decode(text);
    } on FormatException {
      throw const BackupFormatException(BackupErrorKind.notABackup);
    }
    if (root is! Map<String, dynamic> || root['format'] != formatId) {
      throw const BackupFormatException(BackupErrorKind.notABackup);
    }
    final version = root['version'];
    if (version is! int || version > currentVersion) {
      throw BackupFormatException(
        BackupErrorKind.unsupportedVersion,
        '$version',
      );
    }
    try {
      final createdAt = DateTime.parse(root['createdAt'] as String);
      final connections = (root['connections'] as List<dynamic>).map((item) {
        final map = item as Map<String, dynamic>;
        final token = map['token'] as String?;
        return BackupConnection(
          connection: InfluxConnection.fromJson(map),
          token: token == null || token.isEmpty ? null : token,
        );
      }).toList();
      final widgets = (root['widgets'] as List<dynamic>)
          .map(
            (item) => WidgetDefinition.fromJson(item as Map<String, dynamic>),
          )
          .toList();
      return AppBackup(
        createdAt: createdAt,
        connections: connections,
        widgets: widgets,
      );
    } catch (e) {
      throw BackupFormatException(BackupErrorKind.invalidContent, '$e');
    }
  }
}
