import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../boards/domain/board_card.dart';
import 'tts_engine.dart';

/// Toca um áudio gravado.
abstract interface class RecordedAudioPlayer {
  /// Toca o áudio salvo [mediaId] e termina quando ele acaba (ou é
  /// interrompido). `false` se ele ainda não está no aparelho (ex.:
  /// download pendente).
  Future<bool> play(String mediaId);

  /// Toca um áudio que ainda não foi salvo (prévia no editor); termina
  /// quando ele acaba.
  Future<void> playBytes(Uint8List bytes);

  Future<void> stop();

  /// Folga de silêncio posta antes das falas geradas (MP3).
  set leadIn(Duration value);

  /// Deixa estes áudios prontos para tocar sem espera (os que já estão no
  /// aparelho).
  Future<void> preload(Iterable<String> mediaIds);
}

/// Decide como um card fala, nesta ordem: voz gravada, fala gerada por voz
/// neural (se ligada e ainda igual ao texto do card), voz do aparelho.
/// Cada etapa só vale se o arquivo já está no aparelho.
final class SpeechService {
  SpeechService(this._engine, {this._recorded});

  final TtsEngine _engine;
  final RecordedAudioPlayer? _recorded;

  /// O que está tocando agora: o id do card, [previewKey] para prévias e
  /// amostras, ou nulo quando nada toca. A tela usa para animar.
  final ValueNotifier<String?> speaking = ValueNotifier(null);

  /// Valor de [speaking] para o que não é um card (prévia, amostra de voz).
  static const previewKey = '';

  int _run = 0;

  /// Marca [key] como tocando enquanto [body] roda. Se outra fala começar
  /// no meio, ela assume a marca.
  Future<void> _track(String key, Future<void> Function() body) async {
    final run = ++_run;
    speaking.value = key;
    try {
      await body();
    } finally {
      if (_run == run) speaking.value = null;
    }
  }

  Future<void> sayCard(BoardCard card) => _track(card.id, () async {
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
    await _say(card.spokenText);
  });

  /// Deixa prontos os áudios destes cards (gravados e, com a voz neural
  /// ligada, as falas geradas), para o toque soar na hora.
  Future<void> preload(Iterable<BoardCard> cards) async {
    final recorded = _recorded;
    if (recorded == null) return;
    await recorded.preload([
      for (final card in cards) ...[
        if (card.audioId case final id?) id,
        if (card.audioId == null && settings.neural && card.hasFreshNeural)
          card.ttsAudioId!,
      ],
    ]);
  }

  /// Prévia de um áudio ainda não salvo.
  Future<void> playBytes(Uint8List bytes) => _track(previewKey, () async {
    await _engine.stop();
    await _recorded?.playBytes(bytes);
  });

  /// Toca o áudio salvo [mediaId]; sem ele no aparelho, fala [fallback].
  Future<void> playSaved(String mediaId, {required String fallback}) =>
      _track(previewKey, () async {
        final recorded = _recorded;
        if (recorded != null && await recorded.play(mediaId)) return;
        await _say(fallback);
      });

  /// Voz que o app está usando agora (escolhida ou automática).
  TtsVoice? get activeVoice => _activeVoice;
  TtsVoice? _activeVoice;

  Future<List<TtsVoice>> voices() => _engine.voices();

  /// Configuração em uso neste aparelho.
  VoiceSettings get settings => _settings;
  VoiceSettings _settings = const VoiceSettings();

  Future<void> configure(VoiceSettings settings) async {
    _settings = settings;
    _recorded?.leadIn = Duration(milliseconds: settings.leadInMs);
    _activeVoice = await _engine.configure(settings);
  }

  /// Fala [text] com a voz do aparelho (prévia, amostra de voz).
  Future<void> say(String text) => _track(previewKey, () => _say(text));

  Future<void> _say(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _recorded?.stop();
    await _engine.speak(trimmed);
  }
}
