import 'dart:math' as math;
import 'dart:typed_data';

/// Áudio em amostras mono de -1 a 1.
typedef Pcm = ({Float32List samples, int sampleRate});

/// Ajustes de onde a fala começa numa gravação (o card toca a partir dali).
///
/// A gravação é lida em janelas de [frame]. O ruído de fundo é a energia
/// das janelas mais baixas (10% mais silenciosas); a fala começa na
/// primeira janela que fica [aboveNoise] vezes acima dele (+12 dB) por
/// [sustain] seguidas, o que ignora o clique do botão. O corte fica
/// [margin] antes disso, para não comer o começo de sons suaves ("s", "f").
class SpeechTrimConfig {
  const SpeechTrimConfig({
    this.frame = const Duration(milliseconds: 10),
    this.sustain = 3,
    this.aboveNoise = 4.0,
    this.minLevel = 0.002,
    this.belowPeak = 0.1,
    this.minSnr = 6.0,
    this.margin = const Duration(milliseconds: 100),
    this.minCut = const Duration(milliseconds: 60),
    this.fadeIn = const Duration(milliseconds: 10),
  });

  final Duration frame;
  final int sustain;
  final double aboveNoise;

  /// Limiar nunca abaixo disto (cerca de -54 dBFS), para sala muito quieta.
  final double minLevel;

  /// Limiar nunca acima de 10% do pico (-20 dB), para sala barulhenta.
  final double belowPeak;

  /// Sem pico pelo menos 6 vezes acima do ruído, não há fala clara: não corta.
  final double minSnr;
  final Duration margin;

  /// Pulos menores que isto não fazem diferença: toca do começo.
  final Duration minCut;
  final Duration fadeIn;
}

int _samplesOf(Duration d, int rate) => d.inMicroseconds * rate ~/ 1000000;

/// Amostra onde a fala começa, ou nulo se não deu para achar fala clara.
int? speechOnset(Pcm pcm, {SpeechTrimConfig config = const SpeechTrimConfig()}) {
  final s = pcm.samples;
  final frameLen = math.max(1, _samplesOf(config.frame, pcm.sampleRate));
  final frames = s.length ~/ frameLen;
  if (frames < config.sustain) return null;

  final rms = Float64List(frames);
  for (var f = 0; f < frames; f++) {
    var sum = 0.0;
    for (var i = f * frameLen; i < (f + 1) * frameLen; i++) {
      sum += s[i] * s[i];
    }
    rms[f] = math.sqrt(sum / frameLen);
  }

  final sorted = Float64List.fromList(rms)..sort();
  final noise = sorted[(frames * 0.1).floor()];
  final peak = sorted.last;
  if (peak < config.minLevel || peak < noise * config.minSnr) return null;

  final threshold = math.min(
    math.max(noise * config.aboveNoise, config.minLevel),
    peak * config.belowPeak,
  );

  var run = 0;
  for (var f = 0; f < frames; f++) {
    run = rms[f] > threshold ? run + 1 : 0;
    if (run == config.sustain) return (f - config.sustain + 1) * frameLen;
  }
  return null;
}

/// Onde o card começa a tocar: [SpeechTrimConfig.margin] antes da fala.
///
/// O arquivo gravado não muda (continua o AAC compacto); quem toca pula
/// esse trecho. Nulo quando não há o que pular (fala logo no começo, sem
/// fala clara).
Duration? speechStart(
  Pcm pcm, {
  SpeechTrimConfig config = const SpeechTrimConfig(),
}) {
  final onset = speechOnset(pcm, config: config);
  if (onset == null) return null;
  final rate = pcm.sampleRate;
  final cut = onset - _samplesOf(config.margin, rate);
  if (cut < _samplesOf(config.minCut, rate)) return null;
  return Duration(microseconds: cut * 1000000 ~/ rate);
}
