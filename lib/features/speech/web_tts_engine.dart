import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'tts_engine.dart';

/// Vozes do navegador, falando direto com a Web Speech API.
///
/// Cria uma fala nova a cada toque e só cancela se algo está tocando. O
/// plugin genérico reaproveitava a mesma fala e cancelava sempre, e o
/// Safari do iPhone às vezes comia o começo da palavra.
final class WebTtsEngine implements TtsEngine {
  web.SpeechSynthesis get _synth => web.window.speechSynthesis;

  VoiceSettings _settings = const VoiceSettings();
  web.SpeechSynthesisVoice? _voice;
  bool _configured = false;

  /// Guarda a fala atual: sem referência, alguns navegadores descartam a
  /// fala no meio e o fim (ou ela toda) não sai.
  web.SpeechSynthesisUtterance? _current;

  /// Termina quando a fala atual acaba.
  Completer<void>? _done;

  void _finish() {
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  static String _id(web.SpeechSynthesisVoice v) =>
      v.voiceURI.isEmpty ? v.name : v.voiceURI;

  static TtsVoice _toVoice(web.SpeechSynthesisVoice v) {
    final uri = v.voiceURI.toLowerCase();
    final quality = uri.contains('premium')
        ? ' (premium)'
        : uri.contains('enhanced')
        ? ' (aprimorada)'
        : '';
    final label = v.name.toLowerCase().contains('(') ? v.name : '${v.name}$quality';
    return TtsVoice(id: _id(v), name: label, locale: v.lang);
  }

  Future<List<web.SpeechSynthesisVoice>> _rawVoices() async {
    // A lista chega depois de a página abrir; tenta por até 3 s.
    for (var attempt = 0; attempt < 15; attempt++) {
      final list = _synth.getVoices().toDart;
      if (list.isNotEmpty) return list;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return const [];
  }

  @override
  Future<List<TtsVoice>> voices() async =>
      uniqueVoices((await _rawVoices()).map(_toVoice));

  @override
  Future<TtsVoice?> configure(VoiceSettings settings) async {
    _settings = settings;
    _configured = true;
    final raw = await _rawVoices();
    web.SpeechSynthesisVoice? chosen;
    final wanted = settings.voiceName;
    if (wanted != null) {
      chosen =
          raw.where((v) => _id(v) == wanted).firstOrNull ??
          raw.where((v) => v.name == wanted).firstOrNull;
    }
    if (chosen == null) {
      final best = pickBestVoice(raw.map(_toVoice).toList());
      if (best != null) chosen = raw.where((v) => _id(v) == best.id).firstOrNull;
    }
    _voice = chosen;
    return chosen == null ? null : _toVoice(chosen);
  }

  @override
  Future<void> speak(String text) async {
    if (!_configured) await configure(_settings);
    _finish();
    if (_synth.speaking || _synth.pending) {
      _synth.cancel();
      // O Safari precisa de um respiro entre cancelar e falar de novo.
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    final utterance = web.SpeechSynthesisUtterance(text)
      ..lang = _voice?.lang ?? 'pt-BR'
      ..rate = _settings.speed;
    final voice = _voice;
    if (voice != null) utterance.voice = voice;
    final done = Completer<void>();
    _done = done;
    void end() {
      if (identical(_current, utterance)) _current = null;
      if (identical(_done, done)) _finish();
    }

    utterance.onend = ((web.Event _) => end()).toJS;
    utterance.onerror = ((web.Event _) => end()).toJS;
    _current = utterance;
    _synth.resume();
    _synth.speak(utterance);
    await done.future.timeout(
      speechTimeout(text, _settings.speed),
      onTimeout: () {},
    );
  }

  @override
  Future<void> stop() async {
    _finish();
    if (_synth.speaking || _synth.pending) _synth.cancel();
  }
}
