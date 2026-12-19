import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../domain/board.dart';

/// Ajustes da grade: colunas, linhas e alinhamento. Cada mudança é gravada
/// na hora e a prancha atrás do painel já mostra o resultado.
Future<void> showBoardLayoutSheet(BuildContext context, String boardId) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (_) => BoardLayoutSheet(boardId: boardId),
  );
}

class BoardLayoutSheet extends ConsumerWidget {
  const BoardLayoutSheet({super.key, required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(boardProvider(boardId)).value;
    if (board == null) return const SizedBox(height: 160);

    void save({int? columns, int? rows, GridAlign? alignX, GridAlign? alignY}) {
      ref
          .read(boardsRepositoryProvider)
          .setLayout(
            board.id,
            columns: columns ?? board.gridColumns,
            rows: rows ?? board.gridRows,
            alignX: alignX ?? board.alignX,
            alignY: alignY ?? board.alignY,
          );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Stepper(
              label: 'Colunas',
              value: board.gridColumns,
              onChanged: (v) => save(columns: v),
            ),
            _Stepper(
              label: 'Linhas',
              value: board.gridRows,
              onChanged: (v) => save(rows: v),
            ),
            const SizedBox(height: 12),
            _AlignPicker(
              label: 'Horizontal',
              value: board.alignX,
              icons: const [
                (GridAlign.start, AppIcons.alignXStart, 'Esquerda'),
                (GridAlign.center, AppIcons.alignXCenter, 'Centro'),
                (GridAlign.end, AppIcons.alignXEnd, 'Direita'),
              ],
              onChanged: (v) => save(alignX: v),
            ),
            const SizedBox(height: 12),
            _AlignPicker(
              label: 'Vertical',
              value: board.alignY,
              icons: const [
                (GridAlign.start, AppIcons.alignYStart, 'Topo'),
                (GridAlign.center, AppIcons.alignYCenter, 'Meio'),
                (GridAlign.end, AppIcons.alignYEnd, 'Base'),
              ],
              onChanged: (v) => save(alignY: v),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: text.titleMedium)),
        IconButton.outlined(
          tooltip: 'Menos $label'.toLowerCase(),
          onPressed: value > Board.minCells ? () => onChanged(value - 1) : null,
          icon: const AppIcon(AppIcons.minus, size: 20),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
        ),
        IconButton.outlined(
          tooltip: 'Mais $label'.toLowerCase(),
          onPressed: value < Board.maxCells ? () => onChanged(value + 1) : null,
          icon: const AppIcon(AppIcons.plus, size: 20),
        ),
      ],
    );
  }
}

class _AlignPicker extends StatelessWidget {
  const _AlignPicker({
    required this.label,
    required this.value,
    required this.icons,
    required this.onChanged,
  });

  final String label;
  final GridAlign value;
  final List<(GridAlign, AppIcons, String)> icons;
  final ValueChanged<GridAlign> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        SegmentedButton<GridAlign>(
          showSelectedIcon: false,
          segments: [
            for (final (align, icon, tip) in icons)
              ButtonSegment(
                value: align,
                tooltip: tip,
                icon: AppIcon(icon, size: 22),
              ),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ],
    );
  }
}
