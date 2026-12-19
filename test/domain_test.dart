import 'package:flutter_test/flutter_test.dart';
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
}
