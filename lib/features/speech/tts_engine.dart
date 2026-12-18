/// Um jeito de transformar texto em fala.
///
/// Hoje só existe [SystemTtsEngine] (voz do sistema, funciona offline).
/// Uma voz Piper no aparelho (sherpa_onnx) ou áudio gerado no servidor
/// entram como novas implementações desta interface.
abstract interface class TtsEngine {
  Future<void> speak(String text);
  Future<void> stop();
}
