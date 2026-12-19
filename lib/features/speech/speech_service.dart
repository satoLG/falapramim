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

/// Decide como um card fala, nesta ordem: voz gravada, fala gerada por voz
/// neural (se ligada e ainda igual ao texto do card), voz do aparelho.
/// Cada etapa só vale se o arquivo já está no aparelho.
final class SpeechService {
  SpeechService(this._engine, {this._recorded});

  final TtsEngine _engine;
  final RecordedAudioPlayer? _recorded;

  Future<void> sayCard(BoardCard card) async {
    final audioId = card.audioId;
    final recorded = _recorded;
    if (recorded != null) {
      final neuralId = settings.neural && card.hasFreshNeural
          ? card.ttsAudioId
          : null;
      for (final id in [audioId, neuralId]) {
        if (id == null) continue;
        await _engine.stop();
        if (await recorded.play(id)) return;
      }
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

  /// Configuração em uso neste aparelho.
  VoiceSettings get settings => _settings;
  VoiceSettings _settings = const VoiceSettings();

  Future<void> configure(VoiceSettings settings) async {
    _settings = settings;
    _activeVoice = await _engine.configure(settings);
  }

  Future<void> say(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _recorded?.stop();
    await _engine.speak(trimmed);
  }
}
