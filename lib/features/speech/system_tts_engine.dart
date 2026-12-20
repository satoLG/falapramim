import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_engine.dart';

/// Voz nativa do iOS e do Android; no web, as vozes do navegador.
///
/// Escolhe uma voz brasileira de verdade: só pedir o idioma `pt-BR` não
/// basta, porque o Safari do iPhone fala com a voz padrão do sistema e
/// pronuncia como outra língua ("pão", "pizza").
final class SystemTtsEngine implements TtsEngine {
  final FlutterTts _tts = FlutterTts();
  VoiceSettings _settings = const VoiceSettings();
  bool _configured = false;
  bool _handlers = false;

  /// Termina quando a fala atual acaba.
  Completer<void>? _done;

  void _finish() {
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  /// Velocidade normal em cada plataforma (as escalas do flutter_tts não
  /// são iguais entre web, iOS e Android).
  static double get _normalRate {
    if (kIsWeb) return 1.0;
    return defaultTargetPlatform == TargetPlatform.iOS ? 0.5 : 1.0;
  }

  @override
  Future<List<TtsVoice>> voices() async {
    // No navegador a lista chega depois de a página abrir; tenta algumas vezes.
    for (var attempt = 0; attempt < 10; attempt++) {
      final raw = await _tts.getVoices;
      final list = <TtsVoice>[
        if (raw is List)
          for (final item in raw)
            if (item is Map && item['name'] != null)
              TtsVoice(
                name: '${item['name']}',
                locale: '${item['locale'] ?? ''}',
              ),
      ];
      if (list.isNotEmpty) return uniqueVoices(list);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return const [];
  }

  @override
  Future<TtsVoice?> configure(VoiceSettings settings) async {
    _settings = settings;
    _configured = true;
    final available = await voices();
    TtsVoice? voice;
    if (settings.voiceName != null) {
      voice = available.where((v) => v.id == settings.voiceName).firstOrNull;
    }
    voice ??= pickBestVoice(available);

    await _tts.setLanguage(voice?.tag ?? 'pt-BR');
    if (voice != null) {
      await _tts.setVoice({'name': voice.name, 'locale': voice.locale});
    }
    await _tts.setSpeechRate(_normalRate * settings.speed);
    await _tts.awaitSpeakCompletion(false);
    if (!_handlers) {
      _handlers = true;
      // Sem o aviso de cancelamento: parar ou falar de novo já encerra a
      // fala anterior aqui, e o aviso atrasado encerraria a nova.
      _tts
        ..setCompletionHandler(_finish)
        ..setErrorHandler((_) => _finish());
    }
    return voice;
  }

  @override
  Future<void> speak(String text) async {
    if (!_configured) await configure(_settings);
    _finish();
    await _tts.stop();
    final done = Completer<void>();
    _done = done;
    await _tts.speak(text);
    await done.future.timeout(
      speechTimeout(text, _settings.speed),
      onTimeout: () {},
    );
  }

  @override
  Future<void> stop() {
    _finish();
    return _tts.stop();
  }
}
