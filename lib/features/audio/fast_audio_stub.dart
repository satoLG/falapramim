import 'dart:typed_data';

/// Fora do navegador não há atalho: o app usa o player comum.
final class FastAudio {
  bool get supported => false;

  bool has(String id) => false;

  Future<bool> prepare(String id, Uint8List bytes) async => false;

  Future<void> play(String id, {Duration lead = Duration.zero}) async {}

  void forget(String id) {}

  void stop() {}
}
