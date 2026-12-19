import 'system_tts_engine.dart';
import 'tts_engine.dart';

/// Voz do sistema no iOS e no Android.
TtsEngine createDeviceTts() => SystemTtsEngine();
