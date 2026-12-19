import 'dart:typed_data';

/// Descobre o tipo de um áudio pelos primeiros bytes.
///
/// O áudio baixado de outro aparelho chega sem o tipo; o player do web
/// precisa dele para tocar.
String sniffAudioMime(Uint8List bytes) {
  bool at(int offset, List<int> sig) {
    if (bytes.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[offset + i] != sig[i]) return false;
    }
    return true;
  }

  if (at(4, const [0x66, 0x74, 0x79, 0x70])) return 'audio/mp4'; // ftyp
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) &&
      at(8, const [0x57, 0x41, 0x56, 0x45])) {
    return 'audio/wav'; // RIFF....WAVE
  }
  if (at(0, const [0x1A, 0x45, 0xDF, 0xA3])) return 'audio/webm';
  if (at(0, const [0x4F, 0x67, 0x67, 0x53])) return 'audio/ogg'; // OggS
  if (at(0, const [0x63, 0x61, 0x66, 0x66])) return 'audio/x-caf'; // caff
  if (bytes.length > 1 && bytes[0] == 0xFF && (bytes[1] & 0xF6) == 0xF0) {
    return 'audio/aac'; // ADTS
  }
  return 'audio/mpeg';
}
