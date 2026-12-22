import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../media/media_store.dart';
import '../speech/speech_service.dart';
import 'audio_format.dart';
import 'fast_audio.dart';

/// Toca o áudio gravado de um card, a partir da cópia local do arquivo.
///
/// No navegador os áudios da prancha aberta ficam decodificados na memória
/// ([preload]) e tocam pela Web Audio, sem atraso. O player comum fica
/// para o resto (aparelho nativo, formato que o navegador não decodifica).
final class MediaAudioPlayer implements RecordedAudioPlayer {
  MediaAudioPlayer(this._media);

  final MediaStore _media;
  final AudioPlayer _player = AudioPlayer();
  final FastAudio _fast = FastAudio();
  final _preparing = <String, Future<bool>>{};

  @override
  Duration leadIn = mp3LeadIn;

  @override
  Future<void> preload(Iterable<String> mediaIds) async {
    if (!_fast.supported) return;
    for (final id in mediaIds.toSet()) {
      await _prepare(id);
    }
  }

  Future<bool> _prepare(String id) {
    if (_fast.has(id)) return Future.value(true);
    return _preparing[id] ??= () async {
      try {
        final bytes = await _media.watch(id).first;
        if (bytes == null || bytes.isEmpty) return false;
        return await _fast.prepare(id, bytes);
      } finally {
        _preparing.remove(id);
      }
    }();
  }

  Future<void> _stopPlayer() async {
    if (_player.state == PlayerState.playing) await _player.stop();
  }

  @override
  Future<bool> play(String mediaId) async {
    _fast.stop();
    if (_fast.has(mediaId) || (_fast.supported && await _prepare(mediaId))) {
      await _stopPlayer();
      await _fast.play(mediaId, lead: leadIn);
      return true;
    }
    final bytes = await _media.watch(mediaId).first;
    if (bytes == null || bytes.isEmpty) return false;
    await playBytes(bytes);
    return true;
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {
    _fast.stop();
    await _player.stop();
    final mime = sniffAudioMime(bytes);
    // Gravação nova (prévia no editor): no navegador toca pela Web Audio,
    // já pulando o silêncio antes da fala, como vai tocar no card.
    if (_fast.supported && mime != 'audio/mpeg') {
      _fast.forget(_previewId);
      if (await _fast.prepare(_previewId, bytes)) {
        await _fast.play(_previewId, lead: leadIn);
        return;
      }
    }
    final source = mime == 'audio/mpeg' ? withLeadingSilence(bytes, lead: leadIn)
        : bytes;
    await _player.play(BytesSource(source, mimeType: mime));
    // Termina quando o áudio acaba ou é parado (outro toque, outra fala).
    if (_player.state != PlayerState.playing) return;
    await _player.onPlayerStateChanged
        .firstWhere((s) => s != PlayerState.playing)
        .timeout(_maxLength, onTimeout: () => PlayerState.stopped);
  }

  static const _previewId = '_preview';

  /// Nenhum áudio do app passa disso (gravação até 10 s; fala neural de
  /// textos longos um pouco mais).
  static const _maxLength = Duration(seconds: 40);

  @override
  Future<void> stop() async {
    _fast.stop();
    await _stopPlayer();
  }
}
