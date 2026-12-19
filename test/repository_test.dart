import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/attachments/attachments.dart';
import 'package:powersync/powersync.dart';
import 'package:pranchas/core/db/schema.dart';
import 'package:pranchas/features/boards/data/boards_repository.dart';
import 'package:pranchas/features/media/media_store.dart';
import 'package:pranchas/features/media/remote_storage.dart';

/// Usa o SQLite real do PowerSync (sem servidor) para checar as consultas
/// e o que vai para a fila de envio.
void main() {
  late Directory dir;
  late PowerSyncDatabase db;
  late MediaStore media;
  late BoardsRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pranchas_test');
    db = PowerSyncDatabase(schema: appSchema, path: p.join(dir.path, 't.db'));
    await db.initialize();
    media = MediaStore(
      db: db,
      remote: LocalOnlyRemoteStorage(),
      local: LocalStorage.inMemory(),
    );
    repo = BoardsRepository(db, media, () => 'user-1');
  });

  tearDown(() async {
    await media.stop();
    await db.close();
    await dir.delete(recursive: true);
  });

  test('cria prancha e cards em ordem e esconde os apagados', () async {
    final boardId = await repo.createBoard(' Comida ');
    final a = await repo.createCard(boardId: boardId, label: 'Água');
    await repo.createCard(boardId: boardId, label: 'Pão', speechText: ' ');

    final boards = await repo.watchBoards().first;
    expect(boards.single.name, 'Comida');

    var cards = await repo.watchCards(boardId).first;
    expect(cards.map((c) => c.label), ['Água', 'Pão']);
    expect(cards.map((c) => c.position), [0, 1]);
    expect(cards.last.speechText, isNull);

    await repo.deleteCard(a);
    cards = await repo.watchCards(boardId).first;
    expect(cards.map((c) => c.label), ['Pão']);

    await repo.deleteBoard(boardId);
    expect(await repo.watchBoards().first, isEmpty);
  });

  test('toda escrita entra na fila de envio com dono e data', () async {
    final boardId = await repo.createBoard('Casa');
    await repo.updateBoard(boardId, name: 'Minha casa', icon: 'house');

    final batch = await db.getCrudBatch(limit: 10);
    final ops = batch!.crud;
    expect(ops.first.op, UpdateType.put);
    expect(ops.first.table, 'boards');
    expect(ops.first.opData!['owner_id'], 'user-1');
    expect(ops.first.opData!['updated_at'], isNotNull);
    expect(ops.last.op, UpdateType.patch);
    expect(ops.last.opData!['name'], 'Minha casa');
  });

  test('imagem salva fica disponível localmente e ligada ao card', () async {
    await media.start();
    final boardId = await repo.createBoard('Animais');
    final cardId = await repo.createCard(boardId: boardId, label: 'Gato');
    final bytes = Uint8List.fromList(List.generate(64, (i) => i));

    await repo.setCardImage(cardId, bytes, mediaType: 'image/png');

    final card = (await repo.watchCards(boardId).first).single;
    expect(card.imageId, isNotNull);

    final stored = await media
        .watch(card.imageId!)
        .firstWhere((b) => b != null)
        .timeout(const Duration(seconds: 5));
    expect(stored, bytes);
  });
}
