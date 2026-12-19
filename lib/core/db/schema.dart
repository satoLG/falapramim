import 'package:powersync/attachments/attachments.dart';
import 'package:powersync/powersync.dart';

/// Esquema local (SQLite). O `id` de cada tabela é criado pelo PowerSync.
///
/// Espelha as tabelas de `supabase/migrations`. A coluna `version` só é
/// escrita pelo servidor; o app grava `updated_at` a cada edição e o
/// servidor descarta escritas mais antigas que a versão salva.
final appSchema = Schema([
  const Table('boards', [
    Column.text('owner_id'),
    Column.text('name'),
    Column.text('icon'),
    Column.integer('grid_columns'),
    Column.integer('grid_rows'),
    Column.text('align_x'),
    Column.text('align_y'),
    Column.integer('position'),
    Column.text('created_at'),
    Column.text('updated_at'),
    Column.text('deleted_at'),
    Column.integer('version'),
  ]),
  const Table(
    'cards',
    [
      Column.text('board_id'),
      Column.text('owner_id'),
      Column.text('label'),
      Column.text('speech_text'),
      Column.text('image_id'),
      Column.text('image_fit'),
      Column.text('audio_id'),
      Column.text('tts_audio_id'),
      Column.text('tts_key'),
      Column.text('color'),
      Column.integer('position'),
      Column.text('created_at'),
      Column.text('updated_at'),
      Column.text('deleted_at'),
      Column.integer('version'),
    ],
    indexes: [
      Index('board', [IndexedColumn('board_id')]),
    ],
  ),
  AttachmentsQueueTable(),
]);

String nowUtc() => DateTime.now().toUtc().toIso8601String();
