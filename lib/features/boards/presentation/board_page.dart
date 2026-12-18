import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../domain/board.dart';
import 'widgets/board_card_tile.dart';
import 'widgets/card_editor_sheet.dart';

/// A prancha em uso: tocar num card fala a palavra.
/// O lápis liga o modo de edição, onde tocar abre o card para editar.
class BoardPage extends ConsumerStatefulWidget {
  const BoardPage({super.key, required this.boardId});

  final String boardId;

  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardProvider(widget.boardId)).value;
    final cards = ref.watch(cardsProvider(widget.boardId));
    final columns = board?.gridColumns ?? 3;

    return Scaffold(
      appBar: AppBar(
        title: Text(board?.name ?? ''),
        actions: [
          if (_editing && board != null)
            IconButton(
              tooltip: 'Colunas',
              onPressed: () => ref
                  .read(boardsRepositoryProvider)
                  .setGridColumns(board.id, board.nextGridColumns),
              icon: const Icon(Icons.grid_view_rounded),
            ),
          IconButton(
            tooltip: _editing ? 'Concluir' : 'Editar',
            isSelected: _editing,
            onPressed: () => setState(() => _editing = !_editing),
            icon: const Icon(Icons.edit_outlined),
            selectedIcon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
      floatingActionButton: _editing
          ? FloatingActionButton(
              tooltip: 'Novo card',
              onPressed: () => showCardEditor(context, boardId: widget.boardId),
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns.clamp(Board.minColumns, Board.maxColumns),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.9,
          ),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final card = list[i];
            return BoardCardTile(
              key: ValueKey(card.id),
              card: card,
              editing: _editing,
              onTap: () => _editing
                  ? showCardEditor(context, boardId: widget.boardId, card: card)
                  : ref.read(speechProvider).sayCard(card),
            );
          },
        ),
      ),
    );
  }
}
