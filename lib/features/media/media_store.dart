import 'dart:async';
import 'dart:typed_data';

import 'package:powersync/attachments/attachments.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Imagens e áudios dos cards.
///
/// O arquivo fica no Supabase Storage e uma cópia fica no aparelho, gerenciada
/// pela fila de anexos do PowerSync: o que foi salvo offline sobe quando a
/// conexão volta, e o que outro aparelho criou é baixado sozinho.
final class MediaStore {
  MediaStore({
    required PowerSyncDatabase db,
    required RemoteStorage remote,
    required LocalStorage local,
  }) : _db = db,
       _local = local,
       _queue = AttachmentQueue(
         db: db,
         remoteStorage: remote,
         localStorage: local,
         watchAttachments: () => db
             .watch(_referencedMediaSql)
             .map(
               (rows) => [
                 for (final row in rows)
                   WatchedAttachmentItem(
                     id: row['id'] as String,
                     fileExtension: fileExtension,
                   ),
               ],
             ),
       );

  final PowerSyncDatabase _db;
  final LocalStorage _local;
  final AttachmentQueue _queue;

  /// Todos os arquivos usam a mesma extensão; o tipo real fica em
  /// `media_type`. Assim o nome local e o remoto saem só do id.
  static const fileExtension = 'dat';

  static const _referencedMediaSql = '''
    SELECT image_id AS id FROM cards
      WHERE image_id IS NOT NULL AND deleted_at IS NULL
    UNION
    SELECT audio_id AS id FROM cards
      WHERE audio_id IS NOT NULL AND deleted_at IS NULL
    UNION
    SELECT tts_audio_id AS id FROM cards
      WHERE tts_audio_id IS NOT NULL AND deleted_at IS NULL
  ''';

  Future<void> start() => _queue.startSync();

  Future<void> stop() => _queue.stopSyncing();

  /// Apaga as cópias locais (ao sair da conta, para não ficarem para quem
  /// entrar depois no mesmo aparelho).
  Future<void> clearLocal() => _local.clear();

  /// Salva o arquivo localmente, chama [link] na mesma transação para
  /// apontar o card para ele e põe o envio na fila.
  Future<String> save(
    Uint8List bytes, {
    required String mediaType,
    required Future<void> Function(SqliteWriteContext tx, String mediaId) link,
  }) async {
    final attachment = await _queue.saveFile(
      data: Stream.value(bytes),
      mediaType: mediaType,
      fileExtension: fileExtension,
      updateHook: (tx, attachment) => link(tx, attachment.id),
    );
    return attachment.id;
  }

  /// Bytes da cópia local, atualizados quando o download termina.
  Stream<Uint8List?> watch(String mediaId) {
    return _db
        .watch(
          'SELECT local_uri FROM attachments_queue WHERE id = ?',
          parameters: [mediaId],
        )
        .map((rows) => rows.isEmpty ? null : rows.first['local_uri'] as String?)
        .distinct()
        .asyncMap(_read);
  }

  Future<Uint8List?> _read(String? localUri) async {
    if (localUri == null || !await _local.fileExists(localUri)) return null;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in _local.readFile(localUri)) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
