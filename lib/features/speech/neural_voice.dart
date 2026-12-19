import 'dart:async';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../boards/data/boards_repository.dart';
import '../boards/domain/board_card.dart';
import 'speech_service.dart';

final _log = Logger('NeuralVoice');

/// Gera fala com voz neural. Nulo quando não deu (sem internet, voz neural
/// não configurada no servidor, limite do mês).
abstract interface class NeuralSynth {
  Future<Uint8List?> synthesize(String text, String voice);
}

/// Pede a fala à função `tts` do Supabase, que fala com o Google.
final class SupabaseNeuralSynth implements NeuralSynth {
  SupabaseNeuralSynth(this._client);

  final SupabaseClient _client;

  @override
  Future<Uint8List?> synthesize(String text, String voice) async {
    try {
      final response = await _client.functions.invoke(
        'tts',
        body: {'text': text, 'voice': voice},
      );
      final data = response.data;
      if (data is Uint8List && data.isNotEmpty) return data;
      if (data is List<int> && data.isNotEmpty) return Uint8List.fromList(data);
      return null;
    } catch (e) {
      _log.info('Voz neural indisponível: $e');
      return null;
    }
  }
}

/// Mantém a fala neural dos cards em dia: gera para cards sem voz gravada
/// cuja fala não existe ou ficou diferente do texto. O áudio vira um arquivo
/// do card e sincroniza com os outros aparelhos como as imagens.
final class NeuralVoiceSync {
  NeuralVoiceSync(this._repo, this._synth, this._speech);

  final BoardsRepository _repo;
  final NeuralSynth _synth;
  final SpeechService _speech;
  bool _running = false;
  final _samples = <String, Future<Uint8List?>>{};

  String get _voice => _speech.settings.neuralVoice;

  /// Gera (se preciso) a fala de um card. `false` se a geração falhou.
  Future<bool> ensure(BoardCard card, {bool force = false}) async {
    if (card.audioId != null) return true; // voz gravada tem preferência
    final text = card.spokenText.trim();
    if (text.isEmpty) return true;
    if (!force && card.hasFreshNeural) return true;
    final voice = _voice;
    final bytes = await _synth.synthesize(text, voice);
    if (bytes == null) return false;
    await _repo.setCardNeuralAudio(
      card.id,
      bytes,
      key: neuralKey(voice, card.spokenText),
    );
    return true;
  }

  /// Amostra de [text] na voz [voice], guardada em memória. Falha não fica
  /// guardada, para tentar de novo no próximo toque.
  Future<Uint8List?> sample(String voice, String text) {
    final key = neuralKey(voice, text);
    return _samples.putIfAbsent(key, () async {
      final bytes = await _synth.synthesize(text, voice);
      if (bytes == null) unawaited(Future(() => _samples.remove(key)));
      return bytes;
    });
  }

  /// Toca a amostra de uma voz neural. `false` se não deu para gerar.
  Future<bool> preview(String voice, String text) async {
    final bytes = await sample(voice, text);
    if (bytes == null) return false;
    await _speech.playBytes(bytes);
    return true;
  }

  Future<void> ensureById(String cardId) async {
    final card = await _repo.getCard(cardId);
    if (card != null) await ensure(card);
  }

  /// Passa por todos os cards. Com [allVoices], refaz também os gerados com
  /// outra voz (quando a pessoa troca a voz neural). Para na primeira falha
  /// para não insistir sem internet ou sem configuração.
  Future<void> backfill({bool allVoices = false}) async {
    if (_running) return;
    _running = true;
    try {
      for (final card in await _repo.cardsWithoutRecording()) {
        final otherVoice = neuralKeyVoice(card.ttsKey) != _voice;
        final ok = await ensure(card, force: allVoices && otherVoice);
        if (!ok) break;
      }
    } finally {
      _running = false;
    }
  }
}
