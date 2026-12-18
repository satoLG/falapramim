import 'dart:async';
import 'dart:typed_data';

import 'package:powersync/attachments/attachments.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Guarda cada arquivo em `<bucket>/<id do usuário>/<arquivo>`, o caminho
/// que as políticas do Storage na migração liberam só para o dono.
final class SupabaseRemoteStorage implements RemoteStorage {
  SupabaseRemoteStorage(this._client, {required this.bucket});

  final SupabaseClient _client;
  final String bucket;

  StorageFileApi get _files => _client.storage.from(bucket);

  String _path(Attachment attachment) {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sem sessão do Supabase');
    return '$userId/${attachment.filename}';
  }

  @override
  Future<void> uploadFile(
    Stream<Uint8List> fileData,
    Attachment attachment,
  ) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in fileData) {
      builder.add(chunk);
    }
    await _files.uploadBinary(
      _path(attachment),
      builder.takeBytes(),
      fileOptions: FileOptions(
        contentType: attachment.mediaType ?? 'application/octet-stream',
        upsert: true,
      ),
    );
  }

  @override
  Future<Stream<List<int>>> downloadFile(Attachment attachment) async {
    final bytes = await _files.download(_path(attachment));
    return Stream.value(bytes);
  }

  @override
  Future<void> deleteFile(Attachment attachment) async {
    await _files.remove([_path(attachment)]);
  }
}

/// Modo sem backend: os arquivos ficam só no aparelho.
final class LocalOnlyRemoteStorage implements RemoteStorage {
  @override
  Future<void> uploadFile(Stream<Uint8List> fileData, Attachment attachment) =>
      fileData.drain<void>();

  @override
  Future<Stream<List<int>>> downloadFile(Attachment attachment) =>
      Future.error(StateError('Sem servidor de arquivos no modo local'));

  @override
  Future<void> deleteFile(Attachment attachment) async {}
}
