import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/providers.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pranchas'),
        actions: [
          if (Env.hasBackend) const SyncIndicator(),
          if (auth.canSignOut)
            IconButton(
              tooltip: 'Sair',
              onPressed: auth.signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nova prancha',
        onPressed: () => _create(context, ref),
        child: const Icon(Icons.add_rounded),
      ),
      body: boards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.2,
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
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.filledTonal(
                tooltip: 'Renomear',
                onPressed: () => Navigator.of(ctx).pop('rename'),
                icon: const Icon(Icons.edit_rounded),
              ),
              IconButton.filledTonal(
                tooltip: 'Apagar',
                onPressed: () => Navigator.of(ctx).pop('delete'),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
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
      color: theme.colorScheme.secondaryContainer,
      child: InkWell(
        onTap: () => context.go('/prancha/${board.id}'),
        onLongPress: () => _options(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              board.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
