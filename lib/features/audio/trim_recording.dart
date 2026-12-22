import 'dart:typed_data';

import 'decode_audio.dart';
import 'speech_trim.dart';

/// Taxa do WAV salvo depois do corte: a mesma da gravação em WAV, boa
/// para voz e ~32 KB por segundo.
const trimmedSampleRate = 16000;

/// Devolve a gravação começando logo antes da fala (em WAV mono de 16 kHz),
/// ou os mesmos [bytes] quando não há silêncio para tirar, a fala não foi
/// achada ou o formato não pode ser lido neste aparelho.
Future<Uint8List> trimRecordingStart(
  Uint8List bytes, {
  SpeechTrimConfig config = const SpeechTrimConfig(),
}) async {
  try {
    final pcm = await decodeAudio(bytes);
    if (pcm == null) return bytes;
    final trimmed = trimLeadingSilence(pcm, config: config);
    if (trimmed == null) return bytes;
    return encodeWav(downsample(trimmed, trimmedSampleRate));
  } catch (_) {
    return bytes;
  }
}
