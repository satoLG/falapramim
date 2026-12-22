import 'audio_session_stub.dart'
    if (dart.library.js_interop) 'audio_session_web.dart';

/// Tipo da sessão de áudio do navegador (`navigator.audioSession`, Safari).
///
/// Para tocar o app usa `playback`: no iPhone a Web Audio toca mesmo com a
/// chave do silencioso. Mas com `playback` o Safari corta o microfone
/// (a especificação encerra a captura fora de `play-and-record` e `auto`),
/// e a gravação falha como "sem acesso ao microfone". Por isso a gravação
/// troca para `play-and-record` enquanto dura e volta para `playback`.
class AudioSessionMode {
  AudioSessionMode(this._apply);

  final void Function(String type) _apply;
  bool _recording = false;

  bool get recording => _recording;

  /// Para tocar. Não muda nada no meio de uma gravação.
  void forPlayback() {
    if (!_recording) _apply('playback');
  }

  void startRecording() {
    _recording = true;
    _apply('play-and-record');
  }

  void endRecording() {
    if (!_recording) return;
    _recording = false;
    _apply('playback');
  }
}

/// A sessão de áudio do app (no aparelho nativo, não faz nada).
final audioSession = AudioSessionMode(setAudioSessionType);
