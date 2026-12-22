import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/providers.dart';
import '../../../core/theme/theme_mode.dart';
import '../../../core/ui/app_icon.dart';
import '../../../core/ui/mascot_help.dart';
import '../../../core/ui/motion.dart';
import '../../../core/ui/board_symbol.dart';
import '../../images/background_remover.dart';
import '../../gaze/gaze_controls.dart';
import '../../gaze/gaze_settings.dart';
import '../../speech/voice_sheet.dart';
import '../domain/board.dart';
import 'widgets/board_dialog.dart';
import 'widgets/sync_indicator.dart';

class BoardsPage extends ConsumerWidget {
  const BoardsPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final existing = ref.read(boardsProvider).value ?? const <Board>[];
    final details = await showBoardDialog(
      context,
      usedByOthers: existing.map((b) => b.icon),
    );
    if (details == null) return;
    final id = await ref
        .read(boardsRepositoryProvider)
        .createBoard(details.name, icon: details.icon);
    // Prancha nova abre já no modo de edição, pronta para o primeiro card.
    if (context.mounted) context.go('/prancha/$id?editar=1');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    ref.watch(userIdProvider); // redesenha ao entrar com Google ou sair
    final boards = ref.watch(boardsProvider);
    final scheme = Theme.of(context).colorScheme;
    // Com a trava do olhar, nada aqui cria, apaga ou muda sem segurar.
    final locked = ref.watch(gazeSettingsProvider.select((s) => s.lock));
    final tracking = ref.watch(gazeSettingsProvider.select((s) => s.tracking));
    final gap = ref.watch(gazeSettingsProvider.select((s) => s.gap));
    // Passou da entrada: baixa em segundo plano o que o recorte de fundo
    // das imagens precisa.
    BackgroundRemover.instance.prepareSoon();

    return Scaffold(
      appBar: AppBar(
        leadingWidth: mascotLeadingWidth,
        leading: const MascotSlot(),
        // No rastreio ocular os botões crescem; o do tema sai para caber
        // tudo na largura do iPhone.
        actions: [
          ...gazeSpaced(tracking, [
            if (Env.hasBackend) const SyncIndicator(),
            const GazeButton(),
            GuardedIconButton(
              icon: AppIcons.voice,
              tooltip: 'Voz',
              onPressed: () => showVoiceSheet(context),
            ),
            if (!locked && !tracking) const ThemeModeButton(),
            if (auth.canSignOut)
              GuardedIconButton(
                icon: AppIcons.logOut,
                tooltip: 'Sair',
                onPressed: auth.signOut,
              )
            else if (auth.isGuest)
              GuardedIconButton(
                icon: AppIcons.logIn,
                tooltip: 'Entrar',
                onPressed: () => context.go('/entrar'),
              ),
          ]),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: locked
          ? null
          : FloatingActionButton(
              tooltip: 'Nova prancha',
              onPressed: () => _create(context, ref),
              child: const AppIcon(AppIcons.plus),
            ),
      body: boards.when(
        loading: () => GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.4,
          ),
          itemCount: 6,
          itemBuilder: (_, _) => const SkeletonBox(),
        ),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? Center(
                child: Text(
                  'Toque em + para criar a primeira prancha',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 18),
                ),
              )
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisSpacing: gap,
                  crossAxisSpacing: gap,
                  childAspectRatio: 1.4,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) =>
                    _BoardTile(board: list[i], locked: locked),
              ),
      ),
    );
  }
}

class _BoardTile extends ConsumerWidget {
  const _BoardTile({required this.board, this.locked = false});

  final Board board;

  /// Trava do olhar: sem o menu de opções (renomear, apagar).
  final bool locked;

  Future<void> _options(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(boardsRepositoryProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        final error = Theme.of(ctx).colorScheme.error;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const AppIcon(AppIcons.pencil),
                  title: const Text('Nome e símbolo'),
                  onTap: () => Navigator.of(ctx).pop('edit'),
                ),
                ListTile(
                  leading: AppIcon(AppIcons.trash, color: error),
                  title: Text('Apagar', style: TextStyle(color: error)),
                  onTap: () => Navigator.of(ctx).pop('delete'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'edit':
        final others = (ref.read(boardsProvider).value ?? const <Board>[])
            .where((b) => b.id != board.id)
            .map((b) => b.icon);
        final details = await showBoardDialog(
          context,
          initialName: board.name,
          initialIcon: board.icon,
          usedByOthers: others,
        );
        if (details != null) {
          await repo.updateBoard(
            board.id,
            name: details.name,
            icon: details.icon,
          );
        }
      case 'delete':
        await repo.deleteBoard(board.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: () => context.go('/prancha/${board.id}'),
        onLongPress: locked ? null : () => _options(context, ref),
        child: Stack(
          children: [
            if (board.icon != null)
              Positioned(
                top: 18,
                left: 20,
                child: BoardSymbol(
                  board.icon!,
                  size: 36,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  board.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (!locked)
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: 'Opções',
                  onPressed: () => _options(context, ref),
                  icon: AppIcon(
                    AppIcons.moreVertical,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
