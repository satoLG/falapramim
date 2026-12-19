import 'package:material_ui/material_ui.dart';

import '../../domain/board.dart';
import '../../domain/board_card.dart';

/// Dispõe os cards numa grade de [columns] x [rows] que cabe na tela.
///
/// Cada card ocupa uma célula. Com menos cards do que células, [alignX] e
/// [alignY] dizem onde eles ficam. Com mais, a grade rola na vertical e os
/// cards mantêm o tamanho.
class BoardGrid extends StatelessWidget {
  const BoardGrid({
    super.key,
    required this.cards,
    required this.columns,
    required this.rows,
    required this.alignX,
    required this.alignY,
    required this.itemBuilder,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 16),
    this.gap = 12,
  });

  final List<BoardCard> cards;
  final int columns;
  final int rows;
  final GridAlign alignX;
  final GridAlign alignY;
  final Widget Function(BuildContext context, BoardCard card) itemBuilder;
  final EdgeInsets padding;
  final double gap;

  static MainAxisAlignment _main(GridAlign a) => switch (a) {
    GridAlign.start => MainAxisAlignment.start,
    GridAlign.center => MainAxisAlignment.center,
    GridAlign.end => MainAxisAlignment.end,
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = columns.clamp(Board.minCells, Board.maxCells);
        final rws = rows.clamp(Board.minCells, Board.maxCells);
        final innerW = box.maxWidth - padding.horizontal;
        final innerH = box.maxHeight - padding.vertical;
        final cellW = ((innerW - gap * (cols - 1)) / cols).clamp(48.0, 2000.0);
        final cellH = ((innerH - gap * (rws - 1)) / rws).clamp(48.0, 2000.0);

        final lines = <List<BoardCard>>[
          for (var i = 0; i < cards.length; i += cols)
            cards.sublist(i, (i + cols).clamp(0, cards.length)),
        ];

        Widget line(List<BoardCard> items) => Row(
          mainAxisAlignment: _main(alignX),
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              SizedBox(
                width: cellW,
                height: cellH,
                child: itemBuilder(context, items[i]),
              ),
            ],
          ],
        );

        final contentH = lines.length * cellH + (lines.length - 1) * gap;
        final children = [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            line(lines[i]),
          ],
        ];

        if (contentH <= innerH + 0.5) {
          return Padding(
            padding: padding,
            child: Column(
              mainAxisAlignment: _main(alignY),
              children: children,
            ),
          );
        }
        return SingleChildScrollView(
          padding: padding,
          child: Column(children: children),
        );
      },
    );
  }
}
