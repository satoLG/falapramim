import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/features/audio/speech_trim.dart';

const rate = 16000;

/// [silence] de ruído baixo, depois [speech] de um tom forte.
Pcm clip({
  int silenceMs = 600,
  int speechMs = 500,
  double noise = 0.001,
  double level = 0.3,
  int? clickAtMs,
}) {
  final random = math.Random(7);
  final silence = silenceMs * rate ~/ 1000;
  final total = silence + speechMs * rate ~/ 1000;
  final s = Float32List(total);
  for (var i = 0; i < total; i++) {
    s[i] = (random.nextDouble() * 2 - 1) * noise;
    if (i >= silence) s[i] += level * math.sin(2 * math.pi * 220 * i / rate);
  }
  if (clickAtMs != null) {
    final at = clickAtMs * rate ~/ 1000;
    for (var i = at; i < at + 80; i++) {
      s[i] = 0.8; // 5 ms: o toque no botão de gravar
    }
  }
  return (samples: s, sampleRate: rate);
}

int ms(int samples) => samples * 1000 ~/ rate;

void main() {
  group('início da fala', () {
    test('acha a fala depois do silêncio', () {
      final onset = speechOnset(clip());
      expect(ms(onset!), inInclusiveRange(590, 610));
    });

    test('ignora o clique curto do botão', () {
      final onset = speechOnset(clip(clickAtMs: 100));
      expect(ms(onset!), inInclusiveRange(590, 610));
    });

    test('só ruído: não acha fala', () {
      expect(speechOnset(clip(speechMs: 0, silenceMs: 1000)), isNull);
    });

    test('fala baixa ainda é achada numa sala quieta', () {
      final onset = speechOnset(clip(level: 0.02, noise: 0.0005));
      expect(ms(onset!), inInclusiveRange(590, 610));
    });
  });

  group('onde o card começa a tocar', () {
    test('100 ms antes da fala', () {
      // 600 ms de silêncio - 100 ms de margem.
      final start = speechStart(clip())!;
      expect(start.inMilliseconds, inInclusiveRange(495, 505));
    });

    test('fala logo no começo: toca do início', () {
      expect(speechStart(clip(silenceMs: 120)), isNull);
    });

    test('sem fala clara: toca do início', () {
      expect(speechStart(clip(speechMs: 0, silenceMs: 1000)), isNull);
    });

    test('margem ajustável', () {
      final start = speechStart(
        clip(),
        config: const SpeechTrimConfig(margin: Duration(milliseconds: 50)),
      )!;
      expect(start.inMilliseconds, inInclusiveRange(545, 555));
    });

    test('vale em 44,1 kHz também', () {
      final c = clip();
      final up = Float32List(c.samples.length * 441 ~/ 160);
      for (var i = 0; i < up.length; i++) {
        up[i] = c.samples[i * 160 ~/ 441];
      }
      final start = speechStart((samples: up, sampleRate: 44100))!;
      expect(start.inMilliseconds, inInclusiveRange(490, 510));
    });
  });
}
