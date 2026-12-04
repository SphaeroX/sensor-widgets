import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/domain/backup/app_backup.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/controllers/connections_controller.dart';
import 'package:sensor_widgets/presentation/controllers/widgets_controller.dart';
import 'package:sensor_widgets/presentation/providers/backup_providers.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/settings/mcp_server_section.dart';

/// App settings: backup export and restore, and on Android the local MCP
/// server.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Guards against double taps while an action (incl. its dialogs) runs.
  bool _running = false;

  /// Shows the progress bar while the data is being replaced.
  bool _restoring = false;

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function(AppLocalizations l10n) action) async {
    if (_running) return;
    final l10n = AppLocalizations.of(context);
    _running = true;
    try {
      await action(l10n);
    } catch (e) {
      _showMessage(l10n.settingsBackupFailed('$e'));
    } finally {
      _running = false;
      if (mounted && _restoring) setState(() => _restoring = false);
    }
  }

  Future<void> _export(AppLocalizations l10n) async {
    final backup = await ref.read(backupServiceProvider).create();
    final saved = await ref
        .read(backupFileGatewayProvider)
        .save(fileName: backup.fileName, content: backup.encode());
    if (saved) _showMessage(l10n.settingsBackupSaved);
  }

  Future<void> _import(AppLocalizations l10n) async {
    final text = await ref.read(backupFileGatewayProvider).pick();
    if (text == null) return;

    final AppBackup backup;
    try {
      backup = AppBackup.decode(text);
    } on BackupFormatException catch (e) {
      _showMessage(switch (e.kind) {
        BackupErrorKind.notABackup => l10n.settingsBackupNotABackup,
        BackupErrorKind.unsupportedVersion =>
          l10n.settingsBackupUnsupportedVersion,
        BackupErrorKind.invalidContent => l10n.settingsBackupInvalid,
      });
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsBackupConfirmTitle),
        content: Text(
          l10n.settingsBackupConfirmBody(
            backup.connections.length,
            backup.widgets.length,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('backup_import_confirm_btn'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsBackupConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _restoring = true);
    await ref.read(backupServiceProvider).restore(backup);
    ref.invalidate(connectionsListProvider);
    ref.invalidate(connectionsControllerProvider);
    ref.invalidate(widgetDefinitionsListProvider);
    ref.invalidate(widgetsControllerProvider);
    ref.invalidate(dashboardPreviewProvider);
    await ref.read(widgetsControllerProvider.future);
    await ref.read(widgetsControllerProvider.notifier).triggerNativeRefresh();
    if (mounted) setState(() => _restoring = false);
    _showMessage(l10n.settingsBackupRestored);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          if (_restoring) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              l10n.settingsBackupSection,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ListTile(
            key: const Key('backup_export_tile'),
            leading: const Icon(Icons.upload_file),
            title: Text(l10n.settingsBackupExport),
            subtitle: Text(l10n.settingsBackupExportHint),
            enabled: !_restoring,
            onTap: () => _run(_export),
          ),
          ListTile(
            key: const Key('backup_import_tile'),
            leading: const Icon(Icons.restore),
            title: Text(l10n.settingsBackupImport),
            subtitle: Text(l10n.settingsBackupImportHint),
            enabled: !_restoring,
            onTap: () => _run(_import),
          ),
          if (defaultTargetPlatform == TargetPlatform.android)
            const McpServerSection(),
        ],
      ),
    );
  }
}
