import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:powersync/powersync.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../../../core/ui/motion.dart';

/// Estado da sincronização com a nuvem, sempre visível e animado quando
/// algo está acontecendo: gira enquanto envia ou baixa, pulsa enquanto
/// conecta ou tenta de novo depois de um erro. Tocar explica o estado.
///
/// Sem conta, mostra a nuvem riscada; tocar só explica.
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value;
    final scheme = Theme.of(context).colorScheme;
    ref.watch(userIdProvider);
    if (ref.watch(authProvider).isGuest) {
      return IconButton(
        tooltip: 'Sem conta: só neste aparelho',
        onPressed: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Sem conta: tudo fica só neste aparelho.'),
            ),
          ),
        icon: AppIcon(AppIcons.cloudOff, size: 28, color: scheme.outline),
      );
    }
    final state = SyncState.of(status);

    final icon = switch (state) {
      SyncState.syncing => Spinning(
        child: AppIcon(AppIcons.refresh, size: 28, color: scheme.onSurface),
      ),
      SyncState.connecting => Pulsing(
        child: AppIcon(AppIcons.cloud, size: 28, color: scheme.onSurface),
      ),
      SyncState.retrying => Pulsing(
        child: AppIcon(AppIcons.cloudAlert, size: 28, color: scheme.error),
      ),
      SyncState.synced => AppIcon(
        AppIcons.cloud,
        size: 28,
        color: scheme.onSurfaceVariant,
      ),
      SyncState.offline => AppIcon(
        AppIcons.cloudOff,
        size: 28,
        color: scheme.outline,
      ),
    };

    return IconButton(
      tooltip: state.label,
      onPressed: () => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.explain(status)))),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: KeyedSubtree(key: ValueKey(state), child: icon),
      ),
    );
  }
}

enum SyncState {
  syncing('Sincronizando'),
  connecting('Conectando à nuvem'),
  retrying('Tentando sincronizar'),
  synced('Sincronizado'),
  offline('Sem conexão');

  const SyncState(this.label);

  final String label;

  static SyncState of(SyncStatus? status) {
    if (status == null) return offline;
    if (status.anyError != null) return retrying;
    if (status.uploading || status.downloading) return syncing;
    if (status.connected) return synced;
    if (status.connecting) return connecting;
    return offline;
  }

  String explain(SyncStatus? status) => switch (this) {
    syncing => 'Enviando e recebendo mudanças da nuvem.',
    connecting => 'Conectando à nuvem…',
    retrying =>
      'Não deu para sincronizar agora. O app tenta de novo sozinho; '
          'nada do que você fez se perde.',
    synced => _syncedText(status?.lastSyncedAt),
    offline =>
      'Sem conexão com a nuvem. Tudo continua funcionando e sincroniza '
          'quando a internet voltar.',
  };

  static String _syncedText(DateTime? at) {
    if (at == null) return 'Tudo sincronizado com a nuvem.';
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Tudo sincronizado. Última vez às '
        '${two(local.hour)}:${two(local.minute)}.';
  }
}
