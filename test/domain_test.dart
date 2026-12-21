import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/core/ui/board_symbol.dart';
import 'package:pranchas/features/boards/domain/board.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/sync/supabase_connector.dart';

void main() {
  group('BoardCard', () {
    test('lê uma linha do banco local', () {
      final card = BoardCard.fromRow({
        'id': 'c1',
        'board_id': 'b1',
        'label': 'Água',
        'speech_text': 'Eu quero água',
        'image_id': null,
        'audio_id': null,
        'color': 'FF90CAF9',
        'position': 2,
      });
      expect(card.label, 'Água');
      expect(card.position, 2);
      expect(card.colorValue, 0xFF90CAF9);
    });

    test('fala o texto próprio quando existe, senão a palavra', () {
      const base = BoardCard(id: 'c1', boardId: 'b1', label: 'Água');
      expect(base.spokenText, 'Água');

      const custom = BoardCard(
        id: 'c1',
        boardId: 'b1',
        label: 'Água',
        speechText: 'Eu quero água',
      );
      expect(custom.spokenText, 'Eu quero água');

      const blank = BoardCard(
        id: 'c1',
        boardId: 'b1',
        label: 'Água',
        speechText: '   ',
      );
      expect(blank.spokenText, 'Água');
    });
  });

  test('Board lê grade e alinhamento, com limites', () {
    final board = Board.fromRow({
      'id': 'b',
      'name': 'Comida',
      'grid_columns': 9,
      'grid_rows': 0,
      'align_x': 'start',
      'align_y': 'qualquer',
    });
    expect(board.gridColumns, Board.maxCells);
    expect(board.gridRows, Board.minCells);
    expect(board.alignX, GridAlign.start);
    expect(board.alignY, GridAlign.center);
  });

  test('erros de dados e de RLS não travam a fila de envio', () {
    expect(isPermanentUploadError('42501'), isTrue);
    expect(isPermanentUploadError('23505'), isTrue);
    expect(isPermanentUploadError('22P02'), isTrue);
    expect(isPermanentUploadError('PGRST301'), isFalse);
    expect(isPermanentUploadError(null), isFalse);
  });

  test('o que foi feito sem conta sobe como da conta que entrou', () {
    expect(
      withOwner({'name': 'Casa', 'owner_id': 'local'}, 'u1'),
      {'name': 'Casa', 'owner_id': 'u1'},
    );
    expect(withOwner({'owner_id': 'u2'}, 'u1'), {'owner_id': 'u2'});
    expect(withOwner({'name': 'Casa'}, 'u1'), {'name': 'Casa'});
    expect(withOwner(null, 'u1'), isNull);
  });

  group('Símbolo e imagem', () {
    test('prancha guarda o símbolo; card preenche o topo por padrão', () {
      final board = Board.fromRow({'id': 'b', 'name': 'Casa', 'icon': 'house'});
      expect(board.icon, 'house');
      expect(BoardCard.fromRow({'id': 'c', 'board_id': 'b'}).imageFit,
          ImageFit.cover);
      expect(ImageFit.parse('contain'), ImageFit.contain);
      expect(ImageFit.parse('qualquer'), ImageFit.cover);
    });

    test('sugere o primeiro símbolo que nenhuma prancha usa', () {
      final first = boardSymbols.keys.first;
      final second = boardSymbols.keys.elementAt(1);
      expect(firstFreeSymbol([]), first);
      expect(firstFreeSymbol([first, null]), second);
      expect(firstFreeSymbol(boardSymbols.keys), first);
    });

    test('cada símbolo do catálogo tem um arquivo', () {
      for (final name in boardSymbols.keys) {
        expect(
          File('assets/symbols/$name.svg').existsSync(),
          isTrue,
          reason: name,
        );
      }
    });
  });
}
