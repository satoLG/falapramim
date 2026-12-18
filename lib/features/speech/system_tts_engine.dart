import 'package:flutter_tts/flutter_tts.dart';

import 'tts_engine.dart';

/// Voz nativa do iOS e do Android; no web, a voz do navegador.
final class SystemTtsEngine implements TtsEngine {
  SystemTtsEngine({this.language = 'pt-BR', this.rate = 0.45});

  final String language;
  final double rate;
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    await _tts.setLanguage(language);
    await _tts.setSpeechRate(rate);
    await _tts.awaitSpeakCompletion(false);
    _ready = true;
  }

  @override
  Future<void> speak(String text) async {
    await _ensureReady();
    await _tts.stop();
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();
}
