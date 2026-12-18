import '../boards/domain/board_card.dart';
import 'tts_engine.dart';

/// Toca um áudio salvo no card.
abstract interface class RecordedAudioPlayer {
  Future<void> play(String mediaId);
}

/// Decide como um card fala: áudio gravado quando existe e há player,
/// senão o texto do card na voz escolhida.
final class SpeechService {
  SpeechService(this._engine, {this._recorded});

  final TtsEngine _engine;
  final RecordedAudioPlayer? _recorded;

  Future<void> sayCard(BoardCard card) async {
    final audioId = card.audioId;
    final recorded = _recorded;
    if (audioId != null && recorded != null) {
      await recorded.play(audioId);
      return;
    }
    await say(card.spokenText);
  }

  Future<void> say(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _engine.speak(trimmed);
  }
}
