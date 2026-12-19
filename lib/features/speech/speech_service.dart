import 'dart:typed_data';

import '../boards/domain/board_card.dart';
import 'tts_engine.dart';

/// Toca um áudio gravado.
abstract interface class RecordedAudioPlayer {
  /// Toca o áudio salvo [mediaId]. `false` se ele ainda não está no
  /// aparelho (ex.: download pendente).
  Future<bool> play(String mediaId);

  /// Toca um áudio que ainda não foi salvo (prévia no editor).
  Future<void> playBytes(Uint8List bytes);

  Future<void> stop();
}

/// Decide como um card fala: áudio gravado quando existe e já está no
/// aparelho, senão o texto do card na voz escolhida.
final class SpeechService {
  SpeechService(this._engine, {this._recorded});

  final TtsEngine _engine;
  final RecordedAudioPlayer? _recorded;

  Future<void> sayCard(BoardCard card) async {
    final audioId = card.audioId;
    final recorded = _recorded;
    if (audioId != null && recorded != null) {
      await _engine.stop();
      if (await recorded.play(audioId)) return;
    }
    await say(card.spokenText);
  }

  /// Prévia de um áudio ainda não salvo.
  Future<void> playBytes(Uint8List bytes) async {
    await _engine.stop();
    await _recorded?.playBytes(bytes);
  }

  /// Toca o áudio salvo [mediaId]; sem ele no aparelho, fala [fallback].
  Future<void> playSaved(String mediaId, {required String fallback}) async {
    final recorded = _recorded;
    if (recorded != null && await recorded.play(mediaId)) return;
    await say(fallback);
  }

  /// Voz que o app está usando agora (escolhida ou automática).
  TtsVoice? get activeVoice => _activeVoice;
  TtsVoice? _activeVoice;

  Future<List<TtsVoice>> voices() => _engine.voices();

  Future<void> configure(VoiceSettings settings) async {
    _activeVoice = await _engine.configure(settings);
  }

  Future<void> say(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _recorded?.stop();
    await _engine.speak(trimmed);
  }
}
