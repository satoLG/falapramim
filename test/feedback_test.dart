import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranchas/core/providers.dart';
import 'package:pranchas/core/theme/app_theme.dart';
import 'package:pranchas/core/ui/motion.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/boards/presentation/widgets/board_card_tile.dart';
import 'package:pranchas/features/speech/speech_service.dart';
import 'package:pranchas/features/speech/tts_engine.dart';

/// Voz falsa que só termina de falar quando o teste manda.
final class SlowTts implements TtsEngine {
  Completer<void>? current;

  @override
  Future<void> speak(String text) {
    final done = Completer<void>();
    current = done;
    return done.future;
  }

  @override
  Future<void> stop() async {
    current?.complete();
    current = null;
  }

  @override
  Future<List<TtsVoice>> voices() async => const [];

  @override
  Future<TtsVoice?> configure(VoiceSettings settings) async => null;
}

void main() {
  group('marca o que está falando', () {
    const agua = BoardCard(id: 'agua', boardId: 'b', label: 'Água');
    const pao = BoardCard(id: 'pao', boardId: 'b', label: 'Pão');

    test('enquanto fala e limpa no fim', () async {
      final tts = SlowTts();
      final speech = SpeechService(tts);

      final talking = speech.sayCard(agua);
      await pumpEventQueue();
      expect(speech.speaking.value, 'agua');

      tts.current!.complete();
      await talking;
      expect(speech.speaking.value, isNull);
    });

    test('outro card no meio assume a marca', () async {
      final tts = SlowTts();
      final speech = SpeechService(tts);

      final first = speech.sayCard(agua);
      await pumpEventQueue();
      final firstDone = tts.current!;
      final second = speech.sayCard(pao);
      await pumpEventQueue();
      expect(speech.speaking.value, 'pao');

      // O primeiro terminar não apaga a marca do segundo.
      firstDone.complete();
      await first;
      expect(speech.speaking.value, 'pao');

      tts.current!.complete();
      await second;
      expect(speech.speaking.value, isNull);
    });

    test('prévias usam a marca própria', () async {
      final tts = SlowTts();
      final speech = SpeechService(tts);

      final talking = speech.say('teste');
      await pumpEventQueue();
      expect(speech.speaking.value, SpeechService.previewKey);
      tts.current!.complete();
      await talking;
      expect(speech.speaking.value, isNull);
    });
  });

  Future<void> pumpTile(
    WidgetTester tester,
    BoardCard card, {
    bool speaking = false,
    Uint8List? bytes,
  }) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          mediaBytesProvider('img').overrideWith((_) => Stream.value(bytes)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 180,
                height: 220,
                child: BoardCardTile(
                  card: card,
                  onTap: () {},
                  speaking: speaking,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('card falando mostra as ondas de som', (tester) async {
    const card = BoardCard(id: 'c', boardId: 'b', label: 'Água');
    await pumpTile(tester, card, speaking: true);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SoundWaves), findsOneWidget);

    await pumpTile(tester, card);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SoundWaves), findsNothing);
  });

  testWidgets('imagem ainda não baixada mostra o placeholder animado', (
    tester,
  ) async {
    const card = BoardCard(
      id: 'c',
      boardId: 'b',
      label: 'Pizza',
      imageId: 'img',
    );
    await pumpTile(tester, card);
    await tester.pump();
    expect(find.byType(ImagePlaceholder), findsOneWidget);
  });
}
