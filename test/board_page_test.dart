import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranchas/core/providers.dart';
import 'package:pranchas/core/ui/app_icon.dart';
import 'package:pranchas/features/boards/domain/board.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/boards/presentation/board_page.dart';
import 'package:pranchas/features/speech/speech_service.dart';
import 'package:pranchas/features/speech/tts_engine.dart';

final class FakeTts implements TtsEngine {
  final spoken = <String>[];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  Future<List<TtsVoice>> voices() async => const [];

  @override
  Future<TtsVoice?> configure(VoiceSettings settings) async => null;
}

final class FakeRecorded implements RecordedAudioPlayer {
  FakeRecorded({this.available = true});

  final bool available;
  final played = <String>[];

  @override
  Future<bool> play(String mediaId) async {
    if (!available) return false;
    played.add(mediaId);
    return true;
  }

  @override
  Future<void> playBytes(Uint8List bytes) async {}

  @override
  set leadIn(Duration value) {}

  @override
  Future<void> preload(Iterable<String> mediaIds) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  const board = Board(id: 'b1', name: 'Comida', gridColumns: 3);
  const cards = [
    BoardCard(
      id: 'c1',
      boardId: 'b1',
      label: 'Água',
      speechText: 'Eu quero água',
    ),
    BoardCard(id: 'c2', boardId: 'b1', label: 'Pão'),
  ];

  Future<FakeTts> pumpBoard(
    WidgetTester tester, {
    List<BoardCard> cards = cards,
    bool startEditing = false,
  }) async {
    final tts = FakeTts();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          boardProvider('b1').overrideWith((_) => Stream.value(board)),
          cardsProvider('b1').overrideWith((_) => Stream.value(cards)),
          speechProvider.overrideWithValue(SpeechService(tts)),
        ],
        child: MaterialApp(
          home: BoardPage(boardId: 'b1', startEditing: startEditing),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tts;
  }

  testWidgets('mostra a prancha e fala o card tocado', (tester) async {
    final tts = await pumpBoard(tester);

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Água'), findsOneWidget);
    expect(find.text('Pão'), findsOneWidget);

    await tester.tap(find.text('Água'));
    await tester.tap(find.text('Pão'));
    expect(tts.spoken, ['Eu quero água', 'Pão']);
  });

  testWidgets('no modo de edição o toque não fala', (tester) async {
    final tts = await pumpBoard(tester);

    await tester.tap(find.byTooltip('Editar'));
    await tester.pump();
    expect(find.byTooltip('Novo card'), findsOneWidget);
    expect(find.byTooltip('Grade'), findsOneWidget);
    expect(find.byTooltip('Concluir'), findsOneWidget);

    await tester.tap(find.text('Pão'));
    await tester.pumpAndSettle();
    expect(tts.spoken, isEmpty);
    expect(find.byTooltip('Salvar'), findsOneWidget);
  });

  testWidgets('prancha vazia mostra botão grande para o primeiro card', (
    tester,
  ) async {
    await pumpBoard(tester, cards: const []);
    expect(find.text('Primeiro card'), findsOneWidget);

    await tester.tap(find.text('Primeiro card'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Salvar'), findsOneWidget);
  });

  testWidgets('prancha nova abre no modo de edição', (tester) async {
    await pumpBoard(tester, startEditing: true);
    expect(find.byTooltip('Concluir'), findsOneWidget);
    expect(find.byTooltip('Novo card'), findsOneWidget);
  });

  testWidgets('ícone do botão cheio usa a cor de contraste do fundo', (
    tester,
  ) async {
    await pumpBoard(tester, startEditing: true);
    final context = tester.element(find.byType(FilledIconAction));
    final scheme = Theme.of(context).colorScheme;
    final icon = tester.widget<AppIcon>(
      find.descendant(
        of: find.byType(FilledIconAction),
        matching: find.byType(AppIcon),
      ),
    );
    expect(icon.color, scheme.onPrimary);
  });

  test('sem o áudio no aparelho, o card fala com a voz', () async {
    final tts = FakeTts();
    final speech = SpeechService(
      tts,
      recorded: FakeRecorded(available: false),
    );
    await speech.sayCard(
      const BoardCard(id: 'c', boardId: 'b', label: 'Oi', audioId: 'a1'),
    );
    expect(tts.spoken, ['Oi']);
  });

  test('áudio gravado tem preferência sobre a voz', () async {
    final tts = FakeTts();
    final recorded = FakeRecorded();
    final speech = SpeechService(tts, recorded: recorded);

    await speech.sayCard(
      const BoardCard(id: 'c', boardId: 'b', label: 'Oi', audioId: 'a1'),
    );
    await speech.sayCard(
      const BoardCard(id: 'd', boardId: 'b', label: 'Tchau'),
    );

    expect(recorded.played, ['a1']);
    expect(tts.spoken, ['Tchau']);
  });

  test('ordem da fala: gravada, neural, aparelho', () async {
    final tts = FakeTts();
    final recorded = FakeRecorded();
    final speech = SpeechService(tts, recorded: recorded);
    final key = neuralKey('pt-BR-Chirp3-HD-Kore', 'Pão');

    await speech.sayCard(
      BoardCard(
        id: 'a',
        boardId: 'b',
        label: 'Pão',
        audioId: 'gravada',
        ttsAudioId: 'neural',
        ttsKey: key,
      ),
    );
    await speech.sayCard(
      BoardCard(
        id: 'b',
        boardId: 'b',
        label: 'Pão',
        ttsAudioId: 'neural',
        ttsKey: key,
      ),
    );
    // Texto mudou depois de gerar: a fala neural ficou velha.
    await speech.sayCard(
      BoardCard(
        id: 'c',
        boardId: 'b',
        label: 'Pizza',
        ttsAudioId: 'neural',
        ttsKey: key,
      ),
    );

    expect(recorded.played, ['gravada', 'neural']);
    expect(tts.spoken, ['Pizza']);
  });

  test('voz neural desligada usa a voz do aparelho', () async {
    final tts = FakeTts();
    final recorded = FakeRecorded();
    final speech = SpeechService(tts, recorded: recorded);
    await speech.configure(const VoiceSettings(neural: false));

    await speech.sayCard(
      BoardCard(
        id: 'b',
        boardId: 'b',
        label: 'Pão',
        ttsAudioId: 'neural',
        ttsKey: neuralKey('pt-BR-Chirp3-HD-Kore', 'Pão'),
      ),
    );

    expect(recorded.played, isEmpty);
    expect(tts.spoken, ['Pão']);
  });
}
