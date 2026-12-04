import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/mcp/mcp_server_controller.dart';

/// Settings section for the local MCP server (Android only, see
/// `docs/architecture.md`).
class McpServerSection extends ConsumerWidget {
  const McpServerSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(mcpServerControllerProvider);
    final controller = ref.read(mcpServerControllerProvider.notifier);
    final running = state.status == McpServerStatus.running;
    final starting = state.status == McpServerStatus.starting;

    void copy(String text) {
      Clipboard.setData(ClipboardData(text: text));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.settingsMcpCopied)));
    }

    Future<void> confirmNewToken() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.settingsMcpNewTokenConfirmTitle),
          content: Text(l10n.settingsMcpNewTokenConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const Key('mcp_new_token_confirm_btn'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.settingsMcpNewTokenConfirmAction),
            ),
          ],
        ),
      );
      if (confirmed == true) await controller.regenerateToken();
    }

    final error = switch (state.error) {
      McpServerError.noNetwork => l10n.settingsMcpErrorNoNetwork,
      McpServerError.startFailed => l10n.settingsMcpErrorStart(
        state.errorDetails ?? '',
      ),
      null => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
          child: Text(
            l10n.settingsMcpSection,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        SwitchListTile(
          key: const Key('mcp_server_switch'),
          secondary: const Icon(Icons.smart_toy_outlined),
          title: Text(l10n.settingsMcpSwitch),
          subtitle: Text(
            starting ? l10n.settingsMcpStarting : l10n.settingsMcpSwitchHint,
          ),
          value: running || starting,
          onChanged: starting
              ? null
              : (on) => on ? controller.start() : controller.stop(),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              error,
              key: const Key('mcp_error_text'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (running) ...[
          ListTile(
            leading: const Icon(Icons.lan_outlined),
            title: Text(l10n.settingsMcpAddress),
            subtitle: SelectableText(state.url!),
          ),
          ListTile(
            key: const Key('mcp_copy_command_tile'),
            leading: const Icon(Icons.terminal),
            title: Text(l10n.settingsMcpCopyCommand),
            subtitle: Text(l10n.settingsMcpCopyCommandHint),
            onTap: () => copy(state.claudeCommand!),
          ),
          ListTile(
            key: const Key('mcp_copy_token_tile'),
            leading: const Icon(Icons.key_outlined),
            title: Text(l10n.settingsMcpCopyToken),
            subtitle: Text(l10n.settingsMcpCopyTokenHint),
            onTap: () => copy(state.token!),
          ),
          ListTile(
            key: const Key('mcp_new_token_tile'),
            leading: const Icon(Icons.autorenew),
            title: Text(l10n.settingsMcpNewToken),
            subtitle: Text(l10n.settingsMcpNewTokenHint),
            onTap: confirmNewToken,
          ),
        ],
      ],
    );
  }
}
