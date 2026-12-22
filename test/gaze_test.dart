import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranchas/core/providers.dart';
import 'package:pranchas/core/theme/app_theme.dart';
import 'package:pranchas/core/theme/theme_mode.dart';
import 'package:pranchas/features/auth/data/auth_repository.dart';
import 'package:pranchas/features/boards/domain/board.dart';
import 'package:pranchas/features/boards/domain/board_card.dart';
import 'package:pranchas/features/boards/presentation/board_page.dart';
import 'package:pranchas/features/boards/presentation/boards_page.dart';
import 'package:pranchas/features/boards/presentation/widgets/board_card_tile.dart';
import 'package:pranchas/features/gaze/dwell.dart';
import 'package:pranchas/features/gaze/gaze_controls.dart';
import 'package:pranchas/features/gaze/gaze_settings.dart';
import 'package:pranchas/features/speech/speech_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'board_page_test.dart' show FakeTts;

void main() {
  const board = Board(id: 'b1', name: 'Comida');
  const cards = [
    BoardCard(id: 'c1', boardId: 'b1', label: 'Água'),
    BoardCard(id: 'c2', boardId: 'b1', label: 'Pão'),
  ];
  const dwell = Duration(milliseconds: GazeSettings.defaultDwellMs);

  Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  Future<FakeTts> pumpBoard(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
  }) async {
    final tts = FakeTts();
    final preferences = await prefsWith(prefs);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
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

  Future<TestGesture> mouseOver(WidgetTester tester, Finder target) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(target));
    await tester.pump();
    return mouse;
  }

  group('permanência', () {
    testWidgets('ponteiro parado fala o card uma vez só', (tester) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      await mouseOver(tester, find.text('Água'));

      await tester.pump(dwell ~/ 2);
      expect(tts.spoken, isEmpty);

      await tester.pump(dwell ~/ 2 + const Duration(milliseconds: 50));
      expect(tts.spoken, ['Água']);

      // Continuar olhando não repete a palavra.
      await tester.pump(dwell * 3);
      expect(tts.spoken, ['Água']);
    });

    testWidgets('sair e voltar fala de novo', (tester) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      final mouse = await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell + const Duration(milliseconds: 50));

      await mouse.moveTo(tester.getCenter(find.text('Pão')));
      await tester.pump();
      await tester.pump(dwell + const Duration(milliseconds: 50));
      await mouse.moveTo(tester.getCenter(find.text('Água')));
      await tester.pump();
      await tester.pump(dwell + const Duration(milliseconds: 50));

      expect(tts.spoken, ['Água', 'Pão', 'Água']);
    });

    testWidgets('sair antes do tempo não fala', (tester) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      final mouse = await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell ~/ 2);
      await mouse.moveTo(Offset.zero);
      await tester.pump(dwell * 2);
      expect(tts.spoken, isEmpty);
    });

    testWidgets('anel aparece no card enquanto o tempo corre', (tester) async {
      await pumpBoard(tester, prefs: {'gaze_dwell': true});
      final tile = tester.widget<BoardCardTile>(
        find.ancestor(
          of: find.text('Água'),
          matching: find.byType(BoardCardTile),
        ),
      );
      expect(tile.dwellProgress, isNotNull);
      await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell ~/ 2);
      expect(tile.dwellProgress!.value, closeTo(0.5, 0.05));
      expect(find.byType(DwellRing), findsWidgets);
    });

    testWidgets('toque da Permanência do sistema logo depois não repete', (
      tester,
    ) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      final mouse = await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell + const Duration(milliseconds: 50));

      // O sistema também conta o tempo e toca no mesmo lugar.
      await mouse.down(tester.getCenter(find.text('Água')));
      await mouse.up();
      await tester.pump();
      expect(tts.spoken, ['Água']);
    });

    testWidgets('toque antes do tempo fala e cancela a permanência', (
      tester,
    ) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      final mouse = await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell ~/ 3);
      await mouse.down(tester.getCenter(find.text('Água')));
      await mouse.up();
      await tester.pump(dwell * 2);
      expect(tts.spoken, ['Água']);
    });

    testWidgets('toque na tela fala normalmente', (tester) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_dwell': true});
      await tester.tap(find.text('Água'));
      await tester.tap(find.text('Água'));
      await tester.pump(dwell * 2);
      expect(tts.spoken, ['Água', 'Água']);
    });

    testWidgets('desligada, o ponteiro parado não fala', (tester) async {
      final tts = await pumpBoard(tester);
      await mouseOver(tester, find.text('Água'));
      await tester.pump(dwell * 3);
      expect(tts.spoken, isEmpty);
    });

    testWidgets('tempo ajustável', (tester) async {
      final tts = await pumpBoard(
        tester,
        prefs: {'gaze_dwell': true, 'gaze_dwell_ms': 2000},
      );
      await mouseOver(tester, find.text('Pão'));
      await tester.pump(const Duration(milliseconds: 1500));
      expect(tts.spoken, isEmpty);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tts.spoken, ['Pão']);
    });

    testWidgets('no modo de edição a permanência não abre o card', (
      tester,
    ) async {
      await pumpBoard(tester, prefs: {'gaze_dwell': true});
      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();
      await mouseOver(tester, find.text('Pão'));
      await tester.pump(dwell * 2);
      expect(find.byTooltip('Salvar'), findsNothing);
    });
  });

  group('trava', () {
    testWidgets('toque curto no lápis não edita; segurar edita', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBoard(tester, prefs: {'gaze_lock': true});
      final pencil = find.bySemanticsLabel('Editar');
      expect(pencil, findsOneWidget);
      expect(find.byTooltip('Editar'), findsNothing);

      await tester.tap(pencil);
      await tester.pump(GazeSettings.holdTime);
      expect(find.byTooltip('Concluir'), findsNothing);

      final hold = await tester.startGesture(tester.getCenter(pencil));
      await tester.pump();
      await tester.pump(GazeSettings.holdTime ~/ 2);
      await hold.up();
      await tester.pump(GazeSettings.holdTime);
      expect(find.byTooltip('Concluir'), findsNothing);

      final full = await tester.startGesture(tester.getCenter(pencil));
      await tester.pump();
      await tester.pump(GazeSettings.holdTime);
      await tester.pump(const Duration(milliseconds: 50));
      await full.up();
      await tester.pumpAndSettle();
      expect(find.byTooltip('Concluir'), findsOneWidget);
      // Já editando, os botões voltam a ser comuns.
      expect(find.byTooltip('Grade'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('com a trava, tocar no card continua falando', (tester) async {
      final tts = await pumpBoard(tester, prefs: {'gaze_lock': true});
      await tester.tap(find.text('Pão'));
      expect(tts.spoken, ['Pão']);
    });

    testWidgets('lista de pranchas sem criar, apagar nem opções', (
      tester,
    ) async {
      Future<void> pumpList(Map<String, Object> prefs) async {
        final preferences = await prefsWith(prefs);
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
              authProvider.overrideWithValue(LocalAuthRepository()),
              boardsProvider.overrideWith((_) => Stream.value([board])),
            ],
            child: const MaterialApp(home: BoardsPage()),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpList(const {});
      expect(find.byTooltip('Nova prancha'), findsOneWidget);
      expect(find.byTooltip('Opções'), findsOneWidget);

      await pumpList({'gaze_lock': true});
      expect(find.byTooltip('Nova prancha'), findsNothing);
      expect(find.byTooltip('Opções'), findsNothing);
      expect(find.byType(HoldToPress), findsWidgets);
    });
  });

  group('ajustes', () {
    test('ficam salvos no aparelho e respeitam os limites', () async {
      final prefs = await prefsWith(const {});
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      final gaze = container.read(gazeSettingsProvider.notifier);

      expect(container.read(gazeSettingsProvider).tracking, isFalse);
      expect(container.read(gazeSettingsProvider).lock, isFalse);

      gaze.setTracking(true);
      gaze.setDwellMs(99999);
      gaze.setLock(true);
      gaze.setSpacing(0);

      final s = container.read(gazeSettingsProvider);
      expect(s.dwellMs, GazeSettings.maxDwellMs);
      expect(s.spacing, GazeSettings.minSpacing);
      expect(prefs.getBool('gaze_dwell'), isTrue);
      expect(prefs.getBool('gaze_lock'), isTrue);
      expect(prefs.getInt('gaze_dwell_ms'), GazeSettings.maxDwellMs);
    });

    testWidgets('espaço maior deixa os cards mais afastados', (tester) async {
      double gapBetweenCards() =>
          tester.getTopLeft(find.byType(BoardCardTile).at(1)).dx -
          tester.getTopRight(find.byType(BoardCardTile).at(0)).dx;

      await pumpBoard(tester);
      final small = gapBetweenCards();
      await pumpBoard(tester, prefs: {'gaze_spacing': 3});
      expect(gapBetweenCards(), greaterThan(small + 20));
    });

    testWidgets('card tem rótulo e ação de toque na acessibilidade', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBoard(tester);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Água')),
        matchesSemantics(label: 'Água', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });

  group('rastreio ocular', () {
    // A mesma troca de tema que o app faz (app.dart).
    Future<void> pumpPage(
      WidgetTester tester,
      Widget page,
      Map<String, Object> prefs,
    ) async {
      tester.view.physicalSize = const Size(375 * 3, 667 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final preferences = await prefsWith(prefs);
      final tracking = preferences.getBool('gaze_dwell') ?? false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            authProvider.overrideWithValue(LocalAuthRepository()),
            boardsProvider.overrideWith((_) => Stream.value([board])),
            boardProvider('b1').overrideWith((_) => Stream.value(board)),
            cardsProvider('b1').overrideWith((_) => Stream.value(cards)),
            speechProvider.overrideWithValue(SpeechService(FakeTts())),
          ],
          child: MaterialApp(
            theme: tracking
                ? AppTheme.forGaze(AppTheme.light())
                : AppTheme.light(),
            home: page,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double side(WidgetTester tester, String tooltip) =>
        tester.getSize(find.byTooltip(tooltip)).shortestSide;

    testWidgets('botões da barra ficam maiores', (tester) async {
      await pumpPage(tester, const BoardPage(boardId: 'b1'), const {});
      final normal = side(tester, 'Editar');
      await pumpPage(tester, const BoardPage(boardId: 'b1'), {
        'gaze_dwell': true,
      });
      expect(normal, lessThan(AppTheme.gazeButtonSize));
      expect(side(tester, 'Editar'), AppTheme.gazeButtonSize);
      expect(side(tester, 'Voltar'), AppTheme.gazeButtonSize);
    });

    testWidgets('travado, o botão de segurar também cresce', (tester) async {
      await pumpPage(tester, const BoardPage(boardId: 'b1'), {
        'gaze_dwell': true,
        'gaze_lock': true,
      });
      for (final size
          in tester
              .widgetList<HoldToPress>(find.byType(HoldToPress))
              .map((w) => w.size)) {
        expect(size, AppTheme.gazeButtonSize);
      }
      expect(find.byType(HoldToPress), findsNWidgets(2));
    });

    testWidgets('barras cabem num iPhone pequeno', (tester) async {
      await pumpPage(tester, const BoardsPage(), {'gaze_dwell': true});
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Tema escuro'), findsNothing);
      expect(side(tester, 'Rastreio ocular'), AppTheme.gazeButtonSize);

      await pumpPage(tester, const BoardPage(boardId: 'b1'), {
        'gaze_dwell': true,
      });
      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Concluir'), findsOneWidget);
    });

    testWidgets('o ajuste se chama Rastreio ocular', (tester) async {
      await pumpPage(tester, const BoardsPage(), const {});
      await tester.tap(find.byTooltip('Rastreio ocular'));
      await tester.pumpAndSettle();
      expect(find.text('Rastreio ocular'), findsOneWidget);
      expect(find.text('Espaço entre cards'), findsOneWidget);
      expect(find.byTooltip('Mais espaço entre cards'), findsOneWidget);
      expect(find.text('Tempo'), findsNothing);

      await tester.tap(find.text('Rastreio ocular'));
      await tester.pumpAndSettle();
      expect(find.text('Tempo'), findsOneWidget);
      expect(find.byType(GazeSheet), findsOneWidget);
    });
  });
}
