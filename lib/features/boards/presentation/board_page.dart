import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/providers.dart';
import '../../../core/ui/app_icon.dart';
import '../../../core/ui/board_symbol.dart';
import '../../../core/ui/mascot_help.dart';
import '../../../core/ui/motion.dart';
import '../../gaze/dwell.dart';
import '../../gaze/gaze_controls.dart';
import '../../gaze/gaze_settings.dart';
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
  bool _toldEmpty = false;
  Object? _preloaded;

  @override
  void initState() {
    super.initState();
    mascotBoardEditing = _editing;
  }

  void _setEditing(bool value) {
    setState(() => _editing = value);
    mascotBoardEditing = value;
  }

  void _finishEditing() {
    _setEditing(false);
    final hasCards = ref.read(cardsProvider(widget.boardId)).value?.isNotEmpty ?? false;
    if (hasCards) mascotSay('Pronto! Toque num card e eu falo.');
  }

  void _newCard() {
    _setEditing(true);
    showCardEditor(context, boardId: widget.boardId);
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardProvider(widget.boardId)).value;
    final cards = ref.watch(cardsProvider(widget.boardId));
    return Scaffold(
      appBar: AppBar(
        // O balãozinho fica no mesmo canto da tela inicial (por cima de
        // todas as telas); voltar, símbolo e nome vêm à direita, todos
        // centrados na mesma linha.
        leadingWidth: mascotLeadingWidth,
        leading: const MascotSlot(),
        titleSpacing: 0,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Fora da edição, com a trava ligada, voltar e editar só agem
            // segurando: o olhar parado não sai da prancha nem edita.
            _BarButton(
              guarded: !_editing,
              icon: AppIcons.arrowLeft,
              tooltip: 'Voltar',
              onPressed: () {
                final navigator = Navigator.of(context);
                if (navigator.canPop()) {
                  navigator.pop();
                } else {
                  context.go('/');
                }
              },
            ),
            if (board?.icon != null) ...[
              const SizedBox(width: 2),
              BoardSymbol(
                board!.icon!,
                size: 30,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ],
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                board?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (Env.hasBackend && !_editing) const SyncIndicator(),
          if (_editing)
            IconButton(
              tooltip: 'Olhar',
              onPressed: () => showGazeSheet(context),
              icon: const AppIcon(AppIcons.eye),
            ),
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
              onPressed: _finishEditing,
            )
          else
            GuardedIconButton(
              icon: AppIcons.pencil,
              tooltip: 'Editar',
              onPressed: () => _setEditing(true),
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
            if (!_toldEmpty) {
              _toldEmpty = true;
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => mascotSay('Prancha vazia. Toque no + para criar o primeiro card.'),
              );
            }
            return Center(
              child: SingleChildScrollView(
                child: _FirstCard(onPressed: _newCard),
              ),
            );
          }
          final speech = ref.watch(speechProvider);
          final gaze = ref.watch(gazeSettingsProvider);
          final dwell = gaze.dwell && !_editing;
          if (!identical(list, _preloaded)) {
            _preloaded = list;
            // Decodifica os áudios já agora, para o toque soar na hora.
            unawaited(speech.preload(list));
          }
          return ValueListenableBuilder<String?>(
            valueListenable: speech.speaking,
            builder: (context, speaking, _) => BoardGrid(
              cards: list,
              columns: board?.gridColumns ?? Board.defaultColumns,
              rows: board?.gridRows ?? Board.defaultRows,
              alignX: board?.alignX ?? GridAlign.center,
              alignY: board?.alignY ?? GridAlign.center,
              gap: gaze.gap,
              // Cada card repinta sozinho (ondas de som, carregando
              // imagem), sem redesenhar a grade inteira.
              itemBuilder: (context, card) => RepaintBoundary(
                key: ValueKey(card.id),
                child: DwellTarget(
                  enabled: dwell,
                  duration: gaze.dwellTime,
                  onActivate: () => _editing
                      ? showCardEditor(
                          context,
                          boardId: widget.boardId,
                          card: card,
                        )
                      : speech.sayCard(card),
                  builder: (context, progress, onTap) => BoardCardTile(
                    card: card,
                    editing: _editing,
                    speaking: !_editing && speaking == card.id,
                    dwellProgress: dwell ? progress : null,
                    onTap: onTap,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Botão da barra: com [guarded], respeita a trava do olhar.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.guarded,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final bool guarded;
  final AppIcons icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => guarded
      ? GuardedIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed)
      : IconButton(tooltip: tooltip, onPressed: onPressed, icon: AppIcon(icon));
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
