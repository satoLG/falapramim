import 'dart:typed_data';

import 'package:powersync/powersync.dart';

import '../../../core/db/schema.dart';
import '../../media/media_store.dart';
import '../domain/board.dart';
import '../domain/board_card.dart';

/// Lê e grava pranchas e cards no banco local. Toda escrita entra na fila
/// do PowerSync e sobe para o Supabase quando houver conexão.
///
/// Exclusões são lógicas (`deleted_at`), para que um aparelho offline não
/// ressuscite um card apagado em outro.
final class BoardsRepository {
  BoardsRepository(this._db, this._media, this._currentUserId);

  final PowerSyncDatabase _db;
  final MediaStore _media;
  final String? Function() _currentUserId;

  String get _ownerId {
    final id = _currentUserId();
    if (id == null) throw StateError('Nenhum usuário logado');
    return id;
  }

  Stream<List<Board>> watchBoards() => _db
      .watch(
        'SELECT * FROM boards WHERE deleted_at IS NULL '
        'ORDER BY position, created_at',
      )
      .map((rows) => rows.map(Board.fromRow).toList());

  Stream<Board?> watchBoard(String id) => _db
      .watch(
        'SELECT * FROM boards WHERE id = ? AND deleted_at IS NULL',
        parameters: [id],
      )
      .map((rows) => rows.isEmpty ? null : Board.fromRow(rows.first));

  Stream<List<BoardCard>> watchCards(String boardId) => _db
      .watch(
        'SELECT * FROM cards WHERE board_id = ? AND deleted_at IS NULL '
        'ORDER BY position, created_at',
        parameters: [boardId],
      )
      .map((rows) => rows.map(BoardCard.fromRow).toList());

  Future<String> createBoard(String name, {String? icon}) async {
    final id = uuid.v4();
    final now = nowUtc();
    await _db.writeTransaction((tx) async {
      final next = await tx.get(
        'SELECT ifnull(max(position), -1) + 1 AS p FROM boards '
        'WHERE deleted_at IS NULL',
      );
      await tx.execute(
        'INSERT INTO boards (id, owner_id, name, icon, grid_columns, '
        'grid_rows, align_x, align_y, position, created_at, updated_at) '
        "VALUES (?, ?, ?, ?, ?, ?, 'center', 'center', ?, ?, ?)",
        [
          id,
          _ownerId,
          name.trim(),
          icon,
          Board.defaultColumns,
          Board.defaultRows,
          next['p'],
          now,
          now,
        ],
      );
    });
    return id;
  }

  Future<void> updateBoard(String id, {required String name, String? icon}) =>
      _db.execute(
        'UPDATE boards SET name = ?, icon = ?, updated_at = ? WHERE id = ?',
        [name.trim(), icon, nowUtc(), id],
      );

  /// Grava a grade e o alinhamento da prancha.
  Future<void> setLayout(
    String id, {
    required int columns,
    required int rows,
    required GridAlign alignX,
    required GridAlign alignY,
  }) => _db.execute(
    'UPDATE boards SET grid_columns = ?, grid_rows = ?, align_x = ?, '
    'align_y = ?, updated_at = ? WHERE id = ?',
    [
      columns.clamp(Board.minCells, Board.maxCells),
      rows.clamp(Board.minCells, Board.maxCells),
      alignX.name,
      alignY.name,
      nowUtc(),
      id,
    ],
  );

  Future<void> deleteBoard(String id) async {
    final now = nowUtc();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE cards SET deleted_at = ?, updated_at = ? '
        'WHERE board_id = ? AND deleted_at IS NULL',
        [now, now, id],
      );
      await tx.execute(
        'UPDATE boards SET deleted_at = ?, updated_at = ? WHERE id = ?',
        [now, now, id],
      );
    });
  }

  Future<String> createCard({
    required String boardId,
    required String label,
    String? speechText,
    String? color,
    ImageFit imageFit = ImageFit.cover,
  }) async {
    final id = uuid.v4();
    final now = nowUtc();
    await _db.writeTransaction((tx) async {
      final next = await tx.get(
        'SELECT ifnull(max(position), -1) + 1 AS p FROM cards '
        'WHERE board_id = ? AND deleted_at IS NULL',
        [boardId],
      );
      await tx.execute(
        'INSERT INTO cards (id, board_id, owner_id, label, speech_text, color, '
        'image_fit, position, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          id,
          boardId,
          _ownerId,
          label.trim(),
          _blankToNull(speechText),
          color,
          imageFit.name,
          next['p'],
          now,
          now,
        ],
      );
    });
    return id;
  }

  Future<void> updateCard(
    String id, {
    required String label,
    String? speechText,
    String? color,
    ImageFit imageFit = ImageFit.cover,
  }) => _db.execute(
    'UPDATE cards SET label = ?, speech_text = ?, color = ?, image_fit = ?, '
    'updated_at = ? WHERE id = ?',
    [
      label.trim(),
      _blankToNull(speechText),
      color,
      imageFit.name,
      nowUtc(),
      id,
    ],
  );

  Future<void> setCardImage(
    String cardId,
    Uint8List bytes, {
    required String mediaType,
  }) => _media.save(
    bytes,
    mediaType: mediaType,
    link: (tx, mediaId) => tx.execute(
      'UPDATE cards SET image_id = ?, updated_at = ? WHERE id = ?',
      [mediaId, nowUtc(), cardId],
    ),
  );

  /// Salva a gravação de voz do card; ela passa a tocar no lugar da voz
  /// automática e sobe para os outros aparelhos como as imagens.
  Future<void> setCardAudio(
    String cardId,
    Uint8List bytes, {
    required String mediaType,
  }) => _media.save(
    bytes,
    mediaType: mediaType,
    link: (tx, mediaId) => tx.execute(
      'UPDATE cards SET audio_id = ?, updated_at = ? WHERE id = ?',
      [mediaId, nowUtc(), cardId],
    ),
  );

  /// Guarda a fala gerada por voz neural, com a chave `voz|texto`.
  Future<void> setCardNeuralAudio(
    String cardId,
    Uint8List bytes, {
    required String key,
  }) => _media.save(
    bytes,
    mediaType: 'audio/mpeg',
    link: (tx, mediaId) => tx.execute(
      'UPDATE cards SET tts_audio_id = ?, tts_key = ?, updated_at = ? '
      'WHERE id = ?',
      [mediaId, key, nowUtc(), cardId],
    ),
  );

  /// Cards que ainda não têm voz gravada (candidatos à fala neural).
  Future<List<BoardCard>> cardsWithoutRecording() async {
    final rows = await _db.getAll(
      'SELECT * FROM cards WHERE deleted_at IS NULL AND audio_id IS NULL',
    );
    return rows.map(BoardCard.fromRow).toList();
  }

  Future<BoardCard?> getCard(String id) async {
    final row = await _db.getOptional(
      'SELECT * FROM cards WHERE id = ? AND deleted_at IS NULL',
      [id],
    );
    return row == null ? null : BoardCard.fromRow(row);
  }

  /// Tira a gravação do card; ele volta a falar com a voz automática.
  Future<void> clearCardAudio(String cardId) => _db.execute(
    'UPDATE cards SET audio_id = NULL, updated_at = ? WHERE id = ?',
    [nowUtc(), cardId],
  );

  Future<void> deleteCard(String id) {
    final now = nowUtc();
    return _db.execute(
      'UPDATE cards SET deleted_at = ?, updated_at = ? WHERE id = ?',
      [now, now, id],
    );
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
