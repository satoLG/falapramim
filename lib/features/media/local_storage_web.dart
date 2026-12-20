import 'dart:js_interop';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:powersync/attachments/attachments.dart';
import 'package:web/web.dart' as web;

/// Web: a cópia local das imagens e áudios fica no Cache Storage do
/// navegador. Assim ela sobrevive a recarregar a página e o app não baixa
/// tudo de novo a cada abertura. Sem Cache Storage (página fora de HTTPS),
/// fica só na memória, como antes.
Future<LocalStorage> createLocalMediaStorage() async {
  if (!web.window.isSecureContext) return LocalStorage.inMemory();
  try {
    final cache = await web.window.caches.open(CacheMediaStorage.cacheName).toDart;
    return CacheMediaStorage(cache);
  } catch (_) {
    return LocalStorage.inMemory();
  }
}

final class CacheMediaStorage implements LocalStorage {
  CacheMediaStorage(this._cache);

  /// Mesmo nome que o `sw.js` preserva ao limpar caches antigos.
  static const cacheName = 'fala-midia';

  web.Cache _cache;

  /// Chave do arquivo: um endereço fictício, só para indexar o cache.
  JSString _key(String path) =>
      '${Uri.base.origin}/__midia/${p.url.normalize(path)}'.toJS;

  Future<web.Response?> _match(String path) async {
    final found =
        await (_cache.match(_key(path)) as JSPromise<JSAny?>).toDart;
    return found == null ? null : found as web.Response;
  }

  @override
  Future<int> saveFile(String filePath, Stream<List<int>> data) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in data) {
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    await _cache.put(_key(filePath), web.Response(bytes.toJS)).toDart;
    return bytes.length;
  }

  @override
  Stream<Uint8List> readFile(String filePath) async* {
    final response = await _match(filePath);
    if (response == null) {
      throw StateError('Arquivo $filePath não está no cache.');
    }
    final buffer = await response.arrayBuffer().toDart;
    yield buffer.toDart.asUint8List();
  }

  @override
  Future<void> deleteFile(String filePath) async {
    await _cache.delete(_key(filePath)).toDart;
  }

  @override
  Future<bool> fileExists(String filePath) async =>
      await _match(filePath) != null;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> clear() async {
    await web.window.caches.delete(cacheName).toDart;
    _cache = await web.window.caches.open(cacheName).toDart;
  }
}
