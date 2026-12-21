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

/// Silêncio padrão posto no começo de um MP3 antes de tocar (ajustável em
/// "Voz": `VoiceSettings.leadInMs`).
///
/// O som do aparelho (sobretudo no iPhone) leva um instante para começar a
/// sair, e a fala gerada pelo Google começa no primeiro milissegundo: sem
/// folga nenhuma o começo da palavra pode sumir ("Dormir" vira "ormir").
const mp3LeadIn = Duration(milliseconds: 100);

/// Devolve o MP3 com [lead] de silêncio no começo; qualquer outro formato
/// volta como veio.
///
/// O silêncio são quadros MP3 do mesmo formato do áudio, com o cabeçalho
/// copiado do primeiro quadro e o resto zerado, que o decodificador toca
/// como silêncio.
Uint8List withLeadingSilence(Uint8List bytes, {Duration lead = mp3LeadIn}) {
  if (lead <= Duration.zero) return bytes;
  if (bytes.length < 4 || bytes[0] != 0xFF || (bytes[1] & 0xE0) != 0xE0) {
    return bytes;
  }
  final version = (bytes[1] >> 3) & 0x3; // 3 = MPEG1, 2 = MPEG2, 0 = MPEG2.5
  final layer = (bytes[1] >> 1) & 0x3; // 1 = Layer III
  final bitrateIndex = bytes[2] >> 4;
  final rateIndex = (bytes[2] >> 2) & 0x3;
  if (version == 1 || layer != 1) return bytes;
  if (bitrateIndex == 0 || bitrateIndex == 15 || rateIndex == 3) return bytes;

  final mpeg1 = version == 3;
  const v1Rates = [44100, 48000, 32000];
  const v1Kbps = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
  const v2Kbps = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
  final sampleRate = v1Rates[rateIndex] ~/ (mpeg1 ? 1 : (version == 2 ? 2 : 4));
  final bitrate = (mpeg1 ? v1Kbps : v2Kbps)[bitrateIndex] * 1000;
  final samplesPerFrame = mpeg1 ? 1152 : 576;
  final frameLength = (mpeg1 ? 144 : 72) * bitrate ~/ sampleRate;

  final frameMicros = samplesPerFrame * 1000000 ~/ sampleRate;
  final frames = (lead.inMicroseconds / frameMicros).ceil();
  final out = Uint8List(frames * frameLength + bytes.length);
  for (var f = 0; f < frames; f++) {
    final o = f * frameLength;
    out[o] = 0xFF;
    out[o + 1] = bytes[1] | 0x01; // sem CRC: os zeros não precisam conferir
    out[o + 2] = bytes[2] & 0xFD; // sem byte de preenchimento
    out[o + 3] = bytes[3];
  }
  out.setRange(frames * frameLength, out.length, bytes);
  return out;
}
