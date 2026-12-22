import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'speech_trim.dart';

/// Lê o áudio em amostras. WAV direto; os outros formatos (o AAC que o
/// Safari grava) pelo decodificador do navegador.
Future<Pcm?> decodeAudio(Uint8List bytes) async {
  final wav = decodeWav(bytes);
  if (wav != null) return wav;
  // Pede já em 16 kHz (o navegador converte com bom filtro); Safari antigo
  // não aceita essa taxa no contexto offline, então tenta 44,1 kHz.
  for (final rate in const [16000, 44100]) {
    final pcm = await _decodeAt(bytes, rate);
    if (pcm != null) return pcm;
  }
  return null;
}

Future<Pcm?> _decodeAt(Uint8List bytes, int rate) async {
  try {
    // Contexto offline: só decodifica, não mexe no som que está tocando.
    final ctx = web.OfflineAudioContext(1.toJS, 1, rate);
    // decodeAudioData consome o buffer: manda uma cópia.
    final copy = Uint8List.fromList(bytes).buffer.toJS;
    final buffer = await ctx.decodeAudioData(copy).toDart;
    final channels = buffer.numberOfChannels;
    final out = Float32List(buffer.length);
    for (var c = 0; c < channels; c++) {
      final data = buffer.getChannelData(c).toDart;
      for (var i = 0; i < out.length; i++) {
        out[i] += data[i] / channels;
      }
    }
    return (samples: out, sampleRate: buffer.sampleRate.round());
  } catch (_) {
    return null;
  }
}
