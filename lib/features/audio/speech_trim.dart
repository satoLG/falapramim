import 'dart:math' as math;
import 'dart:typed_data';

/// Áudio em amostras mono de -1 a 1.
typedef Pcm = ({Float32List samples, int sampleRate});

/// Ajustes de onde a fala começa numa gravação.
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

  /// Cortes menores que isto não valem regravar o arquivo.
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

/// Tira o silêncio do começo, deixando [SpeechTrimConfig.margin] antes da
/// fala e uma entrada suave (sem estalo). Nulo quando não há o que cortar.
Pcm? trimLeadingSilence(
  Pcm pcm, {
  SpeechTrimConfig config = const SpeechTrimConfig(),
}) {
  final onset = speechOnset(pcm, config: config);
  if (onset == null) return null;
  final rate = pcm.sampleRate;
  final cut = onset - _samplesOf(config.margin, rate);
  if (cut < _samplesOf(config.minCut, rate)) return null;

  final out = Float32List.fromList(pcm.samples.sublist(cut));
  final fade = math.min(out.length, _samplesOf(config.fadeIn, rate));
  for (var i = 0; i < fade; i++) {
    out[i] *= i / fade;
  }
  return (samples: out, sampleRate: rate);
}

/// Reduz a taxa de amostragem tirando a média de cada trecho, o que também
/// serve de filtro simples contra chiado. Só reduz; nunca aumenta.
Pcm downsample(Pcm pcm, int target) {
  if (pcm.sampleRate <= target) return pcm;
  final ratio = pcm.sampleRate / target;
  final s = pcm.samples;
  final out = Float32List((s.length / ratio).floor());
  for (var i = 0; i < out.length; i++) {
    final from = (i * ratio).floor();
    final to = math.min(s.length, ((i + 1) * ratio).floor());
    var sum = 0.0;
    for (var j = from; j < to; j++) {
      sum += s[j];
    }
    out[i] = to > from ? sum / (to - from) : 0;
  }
  return (samples: out, sampleRate: target);
}

/// WAV PCM de 16 bits, mono.
Uint8List encodeWav(Pcm pcm) {
  final n = pcm.samples.length;
  final data = ByteData(44 + n * 2);
  void ascii(int at, String text) {
    for (var i = 0; i < text.length; i++) {
      data.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + n * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, pcm.sampleRate, Endian.little);
  data.setUint32(28, pcm.sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final v = (pcm.samples[i].clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(44 + i * 2, v, Endian.little);
  }
  return data.buffer.asUint8List();
}

/// Lê um WAV PCM de 16 bits (qualquer número de canais, misturados em
/// mono). Nulo para qualquer outro formato.
Pcm? decodeWav(Uint8List bytes) {
  if (bytes.length < 12) return null;
  final data = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE') return null;

  int? channels, rate, bits;
  var at = 12;
  while (at + 8 <= bytes.length) {
    final id = tag(at);
    var size = data.getUint32(at + 4, Endian.little);
    final body = at + 8;
    if (id == 'fmt ' && body + 16 <= bytes.length) {
      if (data.getUint16(body, Endian.little) != 1) return null; // só PCM
      channels = data.getUint16(body + 2, Endian.little);
      rate = data.getUint32(body + 4, Endian.little);
      bits = data.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      if (channels == null || rate == null || bits != 16 || channels < 1) {
        return null;
      }
      // Gravações em andamento podem trazer tamanho 0 ou maior que o arquivo.
      if (size == 0 || body + size > bytes.length) size = bytes.length - body;
      final frames = size ~/ (2 * channels);
      final out = Float32List(frames);
      for (var i = 0; i < frames; i++) {
        var sum = 0;
        for (var c = 0; c < channels; c++) {
          sum += data.getInt16(body + (i * channels + c) * 2, Endian.little);
        }
        out[i] = sum / channels / 32768;
      }
      return (samples: out, sampleRate: rate);
    }
    at = body + size + (size & 1);
  }
  return null;
}
