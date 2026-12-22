import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'audio_format.dart';
import 'audio_session.dart';
import 'read_recording.dart';

/// Uma gravação pronta para salvar no card.
typedef RecordedClip = ({Uint8List bytes, String mimeType});

/// Grava a voz da pessoa para um card, com tempo máximo [maxDuration].
///
/// Formato: AAC (m4a), que toca em qualquer aparelho, ~5 KB por segundo.
/// Navegadores que não gravam AAC (Chrome, Firefox) gravam WAV mono de
/// 16 kHz (~32 KB por segundo), que também toca em todos.
class CardAudioRecorder {
  static const maxDuration = Duration(seconds: 10);

  final AudioRecorder _recorder = AudioRecorder();

  /// Pede o microfone e começa. `false` se a pessoa negou o acesso.
  Future<bool> start() async {
    // Safari: com a sessão só para tocar, o microfone não abre.
    audioSession.startRecording();
    try {
      if (!await _recorder.hasPermission()) {
        audioSession.endRecording();
        return false;
      }
      await _begin();
      return true;
    } catch (_) {
      audioSession.endRecording();
      rethrow;
    }
  }

  Future<void> _begin() async {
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
  }

  /// Termina e devolve o áudio (nulo se nada foi gravado).
  Future<RecordedClip?> stop() async {
    final String? path;
    try {
      path = await _recorder.stop();
    } finally {
      audioSession.endRecording();
    }
    if (path == null || path.isEmpty) return null;
    final bytes = await readRecording(path);
    if (bytes.isEmpty) return null;
    return (bytes: bytes, mimeType: sniffAudioMime(bytes));
  }

  Future<void> cancel() async {
    try {
      await _recorder.cancel();
    } finally {
      audioSession.endRecording();
    }
  }

  Future<void> dispose() => _recorder.dispose();
}
