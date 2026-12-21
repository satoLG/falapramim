import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/features/audio/audio_format.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/speech/tts_engine.dart';

void main() {
  group('escolha automática da voz', () {
    test('prefere pt-BR aprimorada a outras vozes', () {
      const voices = [
        TtsVoice(name: 'Samantha', locale: 'en-US'),
        TtsVoice(name: 'Joana', locale: 'pt-PT'),
        TtsVoice(name: 'Luciana', locale: 'pt-BR'),
        TtsVoice(name: 'Luciana (Aprimorada)', locale: 'pt-BR'),
      ];
      expect(pickBestVoice(voices)?.name, 'Luciana (Aprimorada)');
    });

    test('aceita locale com sublinhado e evita vozes de efeito', () {
      const voices = [
        TtsVoice(name: 'Rocko', locale: 'pt_BR'),
        TtsVoice(name: 'Felipe', locale: 'pt_BR'),
      ];
      expect(pickBestVoice(voices)?.name, 'Felipe');
    });

    test('sem português, não escolhe nenhuma', () {
      expect(
        pickBestVoice(const [TtsVoice(name: 'Alex', locale: 'en-US')]),
        isNull,
      );
    });
  });

  test('lista sem vozes repetidas; nomes iguais ganham número', () {
    final list = uniqueVoices(const [
      TtsVoice(id: 'a', name: 'Luciana', locale: 'pt-BR'),
      TtsVoice(id: 'a', name: 'Luciana', locale: 'pt-BR'),
      TtsVoice(id: 'b', name: 'Luciana', locale: 'pt-BR'),
      TtsVoice(id: 'c', name: 'Joana', locale: 'pt-PT'),
    ]);
    expect(list.map((v) => v.name), ['Luciana 1', 'Luciana 2', 'Joana']);
    expect(list.map((v) => v.id), ['a', 'b', 'c']);
  });

  test('chave da fala neural guarda voz e texto', () {
    final key = neuralKey('pt-BR-Chirp3-HD-Charon', 'Eu quero | pão');
    expect(neuralKeyVoice(key), 'pt-BR-Chirp3-HD-Charon');
    expect(neuralKeyText(key), 'Eu quero | pão');
    expect(neuralKeyText(null), isNull);
  });

  group('tipo do áudio pelos bytes', () {
    Uint8List b(List<int> v) => Uint8List.fromList(v);

    test('reconhece m4a, wav e webm', () {
      expect(
        sniffAudioMime(b([0, 0, 0, 0x20, 0x66, 0x74, 0x79, 0x70, 0x4D])),
        'audio/mp4',
      );
      expect(
        sniffAudioMime(
          b([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x41, 0x56, 0x45]),
        ),
        'audio/wav',
      );
      expect(sniffAudioMime(b([0x1A, 0x45, 0xDF, 0xA3, 0])), 'audio/webm');
      expect(sniffAudioMime(b([0xFF, 0xF1, 0x50])), 'audio/aac');
    });
  });

  test('MP3 ganha silêncio no começo; outros formatos não mudam', () {
    // Primeiro quadro como o do Google: MPEG2 Layer III, 32 kb/s, 24 kHz,
    // quadros de 96 bytes e 24 ms.
    final mp3 = Uint8List.fromList([0xFF, 0xF3, 0x44, 0xC4, 1, 2, 3]);
    final out = withLeadingSilence(mp3, lead: const Duration(milliseconds: 300));
    const frames = 13; // 300 ms / 24 ms, arredondado para cima
    expect(out.length, frames * 96 + mp3.length);
    expect(out.sublist(0, 4), [0xFF, 0xF3, 0x44, 0xC4]);
    expect(out.sublist(4, 96).every((b) => b == 0), isTrue);
    expect(out.sublist(96, 100), [0xFF, 0xF3, 0x44, 0xC4]);
    expect(out.sublist(frames * 96), mp3);

    final wav = Uint8List.fromList('RIFF0000WAVE'.codeUnits);
    expect(withLeadingSilence(wav), same(wav));
    expect(withLeadingSilence(mp3, lead: Duration.zero), same(mp3));
  });
}
