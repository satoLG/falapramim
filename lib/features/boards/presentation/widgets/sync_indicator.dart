import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';

/// Ícone discreto do estado da sincronização.
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value;
    final scheme = Theme.of(context).colorScheme;

    final (IconData icon, Color color, String tooltip) = switch (status) {
      null => (Icons.cloud_off_rounded, scheme.outline, 'Offline'),
      _ when status.anyError != null => (
        Icons.cloud_sync_rounded,
        scheme.error,
        'Erro de sincronização',
      ),
      _ when status.uploading || status.downloading => (
        Icons.cloud_sync_rounded,
        scheme.primary,
        'Sincronizando',
      ),
      _ when status.connected => (
        Icons.cloud_done_rounded,
        scheme.primary,
        'Sincronizado',
      ),
      _ => (Icons.cloud_off_rounded, scheme.outline, 'Offline'),
    };

    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Icon(icon, color: color),
      ),
    );
  }
}
