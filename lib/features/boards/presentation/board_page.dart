import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/providers.dart';
import '../../../core/ui/app_icon.dart';
import '../../../core/ui/mascot.dart';
import '../../../core/ui/motion.dart';
import '../domain/board.dart';
import 'widgets/board_card_tile.dart';
import 'widgets/board_grid.dart';
import 'widgets/board_layout_sheet.dart';
import 'widgets/card_editor_sheet.dart';
import 'widgets/sync_indicator.dart';

/// A prancha em uso: tocar num card fala a palavra.
/// O lápis liga o modo de edição, onde tocar abre o card para editar.
/// Prancha recém-criada abre já editando ([startEditing]); prancha vazia
/// mostra um botão grande para criar o primeiro card.
class BoardPage extends ConsumerStatefulWidget {
  const BoardPage({
    super.key,
    required this.boardId,
    this.startEditing = false,
  });

  final String boardId;
  final bool startEditing;

  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  late bool _editing = widget.startEditing;

  void _newCard() {
    setState(() => _editing = true);
    showCardEditor(context, boardId: widget.boardId);
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardProvider(widget.boardId)).value;
    final cards = ref.watch(cardsProvider(widget.boardId));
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
        title: Row(
          children: [
            const _BoardMascot(),
            const SizedBox(width: 8),
            Expanded(
              child: Text(board?.name ?? '', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          if (Env.hasBackend && !_editing) const SyncIndicator(),
          if (_editing && board != null)
            IconButton(
              tooltip: 'Grade',
              onPressed: () => showBoardLayoutSheet(context, board.id),
              icon: const AppIcon(AppIcons.sliders),
            ),
          if (_editing)
            FilledIconAction(
              icon: AppIcons.check,
              tooltip: 'Concluir',
              onPressed: () => setState(() => _editing = false),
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
      floatingActionButton: _editing && (cards.value?.isNotEmpty ?? false)
          ? FloatingActionButton(
              tooltip: 'Novo card',
              onPressed: _newCard,
              child: const AppIcon(AppIcons.plus),
            )
          : null,
      body: cards.when(
        loading: () => const _GridSkeleton(),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Mascot(size: 132),
                    _FirstCard(onPressed: _newCard),
                  ],
                ),
              ),
            );
          }
          final speech = ref.watch(speechProvider);
          return ValueListenableBuilder<String?>(
            valueListenable: speech.speaking,
            builder: (context, speaking, _) => BoardGrid(
              cards: list,
              columns: board?.gridColumns ?? Board.defaultColumns,
              rows: board?.gridRows ?? Board.defaultRows,
              alignX: board?.alignX ?? GridAlign.center,
              alignY: board?.alignY ?? GridAlign.center,
              // Cada card repinta sozinho (ondas de som, carregando
              // imagem), sem redesenhar a grade inteira.
              itemBuilder: (context, card) => RepaintBoundary(
                key: ValueKey(card.id),
                child: BoardCardTile(
                card: card,
                editing: _editing,
                speaking: !_editing && speaking == card.id,
                onTap: () => _editing
                    ? showCardEditor(
                        context,
                        boardId: widget.boardId,
                        card: card,
                      )
                    : speech.sayCard(card),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Prancha vazia: um botão grande, no lugar onde o primeiro card vai ficar.
class _FirstCard extends StatelessWidget {
  const _FirstCard({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          button: true,
          label: 'Criar o primeiro card',
          excludeSemantics: true,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(24),
            child: Ink(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: scheme.outlineVariant, width: 2),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(
                      AppIcons.plus,
                      size: 36,
                      color: scheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Primeiro card',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cards ainda carregando: blocos com brilho no lugar deles.
class _GridSkeleton extends StatelessWidget {
  const _GridSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: GridView.count(
        crossAxisCount: Board.defaultColumns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.85,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < Board.defaultColumns * Board.defaultRows; i++)
            const SkeletonBox(),
        ],
      ),
    );
  }
}

/// Balãozinho no título: fala junto com os cards e olha para a nuvem
/// enquanto sincroniza.
class _BoardMascot extends ConsumerWidget {
  const _BoardMascot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speaking = ref.watch(speechProvider).speaking;
    final status = Env.hasBackend ? ref.watch(syncStatusProvider).value : null;
    final syncing = status != null && (status.uploading || status.downloading);
    return ValueListenableBuilder<String?>(
      valueListenable: speaking,
      builder: (context, key, _) =>
          Mascot(size: 44, talking: key != null, syncing: syncing),
    );
  }
}
