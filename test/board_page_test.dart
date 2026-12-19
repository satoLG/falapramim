import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranchas/core/providers.dart';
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
}

final class FakeRecorded implements RecordedAudioPlayer {
  final played = <String>[];

  @override
  Future<void> play(String mediaId) async => played.add(mediaId);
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

  Future<FakeTts> pumpBoard(WidgetTester tester) async {
    final tts = FakeTts();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          boardProvider('b1').overrideWith((_) => Stream.value(board)),
          cardsProvider('b1').overrideWith((_) => Stream.value(cards)),
          speechProvider.overrideWithValue(SpeechService(tts)),
        ],
        child: const MaterialApp(home: BoardPage(boardId: 'b1')),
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
}
