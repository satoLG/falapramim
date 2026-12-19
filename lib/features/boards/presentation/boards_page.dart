import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/providers.dart';
import '../../../core/theme/theme_mode.dart';
import '../../../core/ui/app_icon.dart';
import '../domain/board.dart';
import 'widgets/name_dialog.dart';
import 'widgets/sync_indicator.dart';

class BoardsPage extends ConsumerWidget {
  const BoardsPage({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await showNameDialog(context);
    if (name == null) return;
    final id = await ref.read(boardsRepositoryProvider).createBoard(name);
    if (context.mounted) context.go('/prancha/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final boards = ref.watch(boardsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas pranchas'),
        actions: [
          if (Env.hasBackend) const SyncIndicator(),
          const ThemeModeButton(),
          if (auth.canSignOut)
            IconButton(
              tooltip: 'Sair',
              onPressed: auth.signOut,
              icon: const AppIcon(AppIcons.logOut),
            ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nova prancha',
        onPressed: () => _create(context, ref),
        child: const AppIcon(AppIcons.plus),
      ),
      body: boards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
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
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.4,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => _BoardTile(board: list[i]),
              ),
      ),
    );
  }
}

class _BoardTile extends ConsumerWidget {
  const _BoardTile({required this.board});

  final Board board;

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
                  title: const Text('Renomear'),
                  onTap: () => Navigator.of(ctx).pop('rename'),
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
      case 'rename':
        final name = await showNameDialog(context, initial: board.name);
        if (name != null) await repo.renameBoard(board.id, name);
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
        onLongPress: () => _options(context, ref),
        child: Stack(
          children: [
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
