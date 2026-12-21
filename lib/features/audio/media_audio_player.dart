import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../media/media_store.dart';
import '../speech/speech_service.dart';
import 'audio_format.dart';

/// Toca o áudio gravado de um card, a partir da cópia local do arquivo.
final class MediaAudioPlayer implements RecordedAudioPlayer {
  MediaAudioPlayer(this._media);

  final MediaStore _media;
  final AudioPlayer _player = AudioPlayer();

  @override
  Duration leadIn = mp3LeadIn;

  @override
  Future<bool> play(String mediaId) async {
    final bytes = await _media.watch(mediaId).first;
    if (bytes == null || bytes.isEmpty) return false;
    await playBytes(bytes);
    return true;
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    await _player.stop();
    final mime = sniffAudioMime(bytes);
    final source = mime == 'audio/mpeg' ? withLeadingSilence(bytes, lead: leadIn)
        : bytes;
    await _player.play(BytesSource(source, mimeType: mime));
    // Termina quando o áudio acaba ou é parado (outro toque, outra fala).
    if (_player.state != PlayerState.playing) return;
    await _player.onPlayerStateChanged
        .firstWhere((s) => s != PlayerState.playing)
        .timeout(_maxLength, onTimeout: () => PlayerState.stopped);
  }

  /// Nenhum áudio do app passa disso (gravação até 10 s; fala neural de
  /// textos longos um pouco mais).
  static const _maxLength = Duration(seconds: 40);

  @override
  Future<void> stop() => _player.stop();
}
