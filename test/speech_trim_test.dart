import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/features/audio/audio_format.dart';
import 'package:pranchas/features/audio/speech_trim.dart';
import 'package:pranchas/features/audio/trim_recording.dart';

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

  group('corte do silêncio', () {
    test('começa 100 ms antes da fala, com entrada suave', () {
      final trimmed = trimLeadingSilence(clip())!;
      // 600 ms de silêncio - 100 ms de margem = 500 ms cortados.
      expect(ms(trimmed.samples.length), inInclusiveRange(595, 605));
      expect(trimmed.samples.first, 0);
    });

    test('fala logo no começo: não corta', () {
      expect(trimLeadingSilence(clip(silenceMs: 120)), isNull);
    });

    test('margem ajustável', () {
      final trimmed = trimLeadingSilence(
        clip(),
        config: const SpeechTrimConfig(margin: Duration(milliseconds: 50)),
      )!;
      expect(ms(trimmed.samples.length), inInclusiveRange(545, 555));
    });
  });

  group('WAV', () {
    test('vai e volta sem perder amostras', () {
      final original = clip(silenceMs: 50, speechMs: 50);
      final back = decodeWav(encodeWav(original))!;
      expect(back.sampleRate, rate);
      expect(back.samples.length, original.samples.length);
      for (var i = 0; i < back.samples.length; i += 97) {
        expect(back.samples[i], closeTo(original.samples[i], 1 / 16000));
      }
    });

    test('estéreo vira mono', () {
      final bytes = encodeWav((samples: Float32List(4), sampleRate: rate));
      final data = ByteData.sublistView(bytes);
      data.setUint16(22, 2, Endian.little); // 2 canais, 2 quadros
      data.setInt16(44, 16384, Endian.little);
      data.setInt16(46, 0, Endian.little);
      final mono = decodeWav(bytes)!;
      expect(mono.samples.length, 2);
      expect(mono.samples[0], closeTo(0.25, 1e-4));
    });

    test('outro formato não é lido como WAV', () {
      expect(decodeWav(Uint8List.fromList(List.filled(64, 0xFF))), isNull);
    });

    test('reduz 48 kHz para 16 kHz', () {
      final pcm = (samples: Float32List(48000), sampleRate: 48000);
      final down = downsample(pcm, 16000);
      expect(down.sampleRate, 16000);
      expect(down.samples.length, 16000);
    });
  });

  group('gravação do card', () {
    test('WAV com silêncio no começo sai cortado', () async {
      final bytes = encodeWav(clip(silenceMs: 800, speechMs: 400));
      final out = await trimRecordingStart(bytes);
      expect(sniffAudioMime(out), 'audio/wav');
      final pcm = decodeWav(out)!;
      // 800 - 100 de margem = 700 ms cortados; ficam 500 ms.
      expect(ms(pcm.samples.length), inInclusiveRange(495, 505));
    });

    test('sem silêncio para tirar, volta o mesmo arquivo', () async {
      final bytes = encodeWav(clip(silenceMs: 50));
      expect(identical(await trimRecordingStart(bytes), bytes), isTrue);
    });

    test('formato que não dá para ler aqui volta como veio', () async {
      final aac = Uint8List.fromList([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70]);
      expect(identical(await trimRecordingStart(aac), aac), isTrue);
    });
  });
}
