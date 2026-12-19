import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/ui/app_icon.dart';
import '../domain/board.dart';
import 'widgets/board_card_tile.dart';
import 'widgets/board_grid.dart';
import 'widgets/board_layout_sheet.dart';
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
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                tooltip: 'Voltar',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const AppIcon(AppIcons.arrowLeft),
              )
            : null,
        title: Text(board?.name ?? ''),
        actions: [
          if (_editing && board != null)
            IconButton(
              tooltip: 'Grade',
              onPressed: () => showBoardLayoutSheet(context, board.id),
              icon: const AppIcon(AppIcons.sliders),
            ),
          if (_editing)
            IconButton.filled(
              tooltip: 'Concluir',
              onPressed: () => setState(() => _editing = false),
              icon: const AppIcon(AppIcons.check),
            )
          else
            IconButton(
              tooltip: 'Editar',
              onPressed: () => setState(() => _editing = true),
              icon: const AppIcon(AppIcons.pencil),
            ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: _editing
          ? FloatingActionButton(
              tooltip: 'Novo card',
              onPressed: () => showCardEditor(context, boardId: widget.boardId),
              child: const AppIcon(AppIcons.plus),
            )
          : null,
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Text(
                _editing ? 'Toque em + para criar um card' : 'Prancha vazia',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 18),
              ),
            );
          }
          return BoardGrid(
            cards: list,
            columns: board?.gridColumns ?? Board.defaultColumns,
            rows: board?.gridRows ?? Board.defaultRows,
            alignX: board?.alignX ?? GridAlign.center,
            alignY: board?.alignY ?? GridAlign.center,
            itemBuilder: (context, card) => BoardCardTile(
              key: ValueKey(card.id),
              card: card,
              editing: _editing,
              onTap: () => _editing
                  ? showCardEditor(context, boardId: widget.boardId, card: card)
                  : ref.read(speechProvider).sayCard(card),
            ),
          );
        },
      ),
    );
  }
}
