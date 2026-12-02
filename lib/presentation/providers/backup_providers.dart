import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/data/backup/backup_service.dart';
import 'package:sensor_widgets/data/platform/backup_file_gateway.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';

/// Provider for creating and restoring backups.
final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    connections: ref.watch(connectionRepositoryProvider),
    widgets: ref.watch(widgetDefinitionRepositoryProvider),
  );
});

/// Provider for the system save/open dialogs of backup files.
final backupFileGatewayProvider = Provider<BackupFileGateway>((ref) {
  return BackupFileGateway();
});
