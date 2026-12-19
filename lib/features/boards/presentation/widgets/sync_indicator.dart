import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';

/// Ícone discreto do estado da sincronização.
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value;
    final scheme = Theme.of(context).colorScheme;

    final (AppIcons icon, Color color, String tooltip) = switch (status) {
      null => (AppIcons.cloudOff, scheme.outline, 'Offline'),
      _ when status.anyError != null => (
        AppIcons.cloudAlert,
        scheme.error,
        'Erro ao sincronizar',
      ),
      _ when status.uploading || status.downloading => (
        AppIcons.refresh,
        scheme.onSurfaceVariant,
        'Sincronizando',
      ),
      _ when status.connected => (
        AppIcons.cloud,
        scheme.onSurfaceVariant,
        'Sincronizado',
      ),
      _ => (AppIcons.cloudOff, scheme.outline, 'Offline'),
    };

    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: AppIcon(icon, size: 22, color: color),
      ),
    );
  }
}
