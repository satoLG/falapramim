import 'dart:typed_data';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranchas/core/providers.dart';
import 'package:pranchas/core/theme/app_theme.dart';
import 'package:pranchas/features/boards/domain/board.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/boards/presentation/widgets/board_card_tile.dart';

/// Critérios fixos do card (CLAUDE.md, "Card da prancha").
/// Se um destes testes falhar, o código está errado, não o teste.

// PNG 1x1 transparente.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Future<void> _pumpCard(
  WidgetTester tester,
  BoardCard card, {
  Size size = const Size(180, 220),
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        mediaBytesProvider('img').overrideWith((_) => Stream.value(_png)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: size,
              child: BoardCardTile(card: card, onTap: () {}),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a palavra fica numa linha só, sem reticências', (tester) async {
    const card = BoardCard(
      id: 'c',
      boardId: 'b',
      label: 'Paralelepípedo gigantesco',
    );
    await _pumpCard(tester, card, size: const Size(120, 150));
    await tester.pump();

    final text = tester.widget<Text>(find.text(card.label));
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(
      find.ancestor(of: find.text(card.label), matching: find.byType(FittedBox)),
      findsOneWidget,
      reason: 'palavra longa encolhe a fonte em vez de quebrar',
    );

    final paragraph = tester.renderObject<RenderParagraph>(
      find.text(card.label),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a imagem fica em cima e é o maior elemento', (tester) async {
    const card = BoardCard(
      id: 'c',
      boardId: 'b',
      label: 'Pizza',
      imageId: 'img',
    );
    await _pumpCard(tester, card);
    await tester.pumpAndSettle();

    final image = tester.getRect(find.byType(CardImage));
    final label = tester.getRect(find.byType(CardLabel));

    expect(image.bottom, lessThanOrEqualTo(label.top));
    expect(image.height, greaterThan(label.height * 2));
    expect(image.width * image.height, greaterThan(label.width * label.height));
  });

  testWidgets('por padrão a imagem preenche o topo de ponta a ponta', (
    tester,
  ) async {
    const card = BoardCard(id: 'c', boardId: 'b', label: 'Pizza', imageId: 'img');
    await _pumpCard(tester, card);
    await tester.pumpAndSettle();

    final tile = tester.getRect(find.byType(BoardCardTile));
    final image = tester.getRect(find.byType(CardImage));
    expect(image.width, tile.width);
    expect(image.top, tile.top);
    expect(tester.widget<CardImage>(find.byType(CardImage)).fit, BoxFit.cover);
  });

  testWidgets('imagem inteira fica dentro da margem do card', (tester) async {
    const card = BoardCard(
      id: 'c',
      boardId: 'b',
      label: 'Pizza',
      imageId: 'img',
      imageFit: ImageFit.contain,
    );
    await _pumpCard(tester, card);
    await tester.pumpAndSettle();

    final tile = tester.getRect(find.byType(BoardCardTile));
    final image = tester.getRect(find.byType(CardImage));
    expect(image.width, lessThan(tile.width));
    expect(tester.widget<CardImage>(find.byType(CardImage)).fit, BoxFit.contain);
  });

  test('prancha nova é grande: 2 colunas x 2 linhas', () {
    expect(Board.defaultColumns, 2);
    expect(Board.defaultRows, 2);
    final fromDb = Board.fromRow({'id': 'b', 'name': 'x'});
    expect(fromDb.gridColumns, 2);
    expect(fromDb.gridRows, 2);
  });
}
