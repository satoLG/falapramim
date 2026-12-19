import 'tts_engine.dart';
import 'web_tts_engine.dart';

/// Vozes do navegador.
TtsEngine createDeviceTts() => WebTtsEngine();
