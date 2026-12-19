import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers.dart';
import '../../core/theme/theme_mode.dart';
import 'tts_engine.dart';

/// Voz e velocidade deste aparelho. Ficam salvas só aqui, porque cada
/// aparelho tem vozes diferentes.
class VoiceSettingsController extends Notifier<VoiceSettings> {
  static const _name = 'voice_name';
  static const _locale = 'voice_locale';
  static const _speed = 'voice_speed';

  static VoiceSettings load(SharedPreferences? prefs) => VoiceSettings(
    voiceName: prefs?.getString(_name),
    voiceLocale: prefs?.getString(_locale),
    speed: (prefs?.getDouble(_speed) ?? 0.9).clamp(
      VoiceSettings.minSpeed,
      VoiceSettings.maxSpeed,
    ),
  );

  @override
  VoiceSettings build() => load(ref.watch(sharedPreferencesProvider));

  /// Escolhe uma voz; nula volta para a escolha automática.
  Future<void> setVoice(TtsVoice? voice) => _apply(state.withVoice(voice));

  Future<void> setSpeed(double speed) => _apply(
    state.copyWith(
      speed: speed.clamp(VoiceSettings.minSpeed, VoiceSettings.maxSpeed),
    ),
  );

  Future<void> _apply(VoiceSettings next) async {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      if (next.voiceName == null) {
        await prefs.remove(_name);
        await prefs.remove(_locale);
      } else {
        await prefs.setString(_name, next.voiceName!);
        await prefs.setString(_locale, next.voiceLocale ?? '');
      }
      await prefs.setDouble(_speed, next.speed);
    }
    await ref.read(speechProvider).configure(next);
  }
}

final voiceSettingsProvider =
    NotifierProvider<VoiceSettingsController, VoiceSettings>(
      VoiceSettingsController.new,
    );
