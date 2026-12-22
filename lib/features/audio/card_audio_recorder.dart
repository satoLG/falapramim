import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'audio_format.dart';
import 'read_recording.dart';
import 'trim_recording.dart';

/// Uma gravação pronta para salvar no card.
typedef RecordedClip = ({Uint8List bytes, String mimeType});

/// Grava a voz da pessoa para um card, com tempo máximo [maxDuration].
///
/// Formato: AAC (m4a), que toca em qualquer aparelho, ~5 KB por segundo.
/// Navegadores que não gravam AAC (Chrome, Firefox) gravam WAV mono de
/// 16 kHz (~32 KB por segundo), que também toca em todos.
///
/// Ao terminar, o silêncio antes da fala sai ([trimRecordingStart]): o card
/// toca já falando. Quando há corte, o áudio salvo é um WAV de 16 kHz.
class CardAudioRecorder {
  static const maxDuration = Duration(seconds: 10);

  final AudioRecorder _recorder = AudioRecorder();

  /// Pede o microfone e começa. `false` se a pessoa negou o acesso.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final aac = !kIsWeb || await _recorder.isEncoderSupported(AudioEncoder.aacLc);
    await _recorder.start(
      aac
          ? const RecordConfig(
              encoder: AudioEncoder.aacLc,
              bitRate: 48000,
              sampleRate: 44100,
              numChannels: 1,
            )
          : const RecordConfig(
              encoder: AudioEncoder.wav,
              sampleRate: 16000,
              numChannels: 1,
            ),
      path: await newRecordingPath(),
    );
    return true;
  }

  /// Termina e devolve o áudio (nulo se nada foi gravado).
  Future<RecordedClip?> stop() async {
    final path = await _recorder.stop();
    if (path == null || path.isEmpty) return null;
    final recorded = await readRecording(path);
    if (recorded.isEmpty) return null;
    final bytes = await trimRecordingStart(recorded);
    return (bytes: bytes, mimeType: sniffAudioMime(bytes));
  }

  Future<void> cancel() => _recorder.cancel();

  Future<void> dispose() => _recorder.dispose();
}
