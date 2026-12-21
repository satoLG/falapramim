import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_services.dart';
import 'core/boot_stage.dart';
import 'core/providers.dart';
import 'core/theme/theme_mode.dart';
import 'core/ui/mascot.dart';
import 'core/ui/startup_error_app.dart';
import 'features/speech/voice_settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Logger.root.level = kDebugMode ? Level.FINE : Level.INFO;
  Logger.root.onRecord.listen((r) {
    debugPrint('[${r.loggerName}] ${r.level.name}: ${r.message}');
  });

  // Se a abertura travar, mostra onde em vez de deixar a tela vazia.
  final watchdog = Timer(const Duration(seconds: 20), () {
    runApp(StartupErrorApp(error: 'A abertura travou no passo: $bootStage'));
  });
  final AppServices services;
  try {
    services = await AppServices.init();
    enterBootStage('preferências');
  } catch (e, stack) {
    watchdog.cancel();
    // Sem isso, um erro na abertura deixa só uma tela vazia.
    Logger('main').severe('Falha ao abrir', e, stack);
    runApp(StartupErrorApp(error: e));
    return;
  }
  final preferences = await SharedPreferences.getInstance();
  // O balãozinho fica no topo de todas as telas: carregado antes, ele já
  // aparece no primeiro quadro.
  await Mascot.preload().timeout(
    const Duration(seconds: 4),
    onTimeout: () => null,
  );
  watchdog.cancel();
  enterBootStage('tela');
  // Voz salva neste aparelho (ou a melhor em pt-BR); sem esperar a lista
  // de vozes para não atrasar a abertura.
  unawaited(
    services.speech.configure(VoiceSettingsController.load(preferences)),
  );
  // Gera a fala neural que faltar (cards criados offline ou em aparelho
  // sem a voz). Espera a abertura e a primeira sincronização.
  final neural = services.neural;
  if (neural != null) {
    unawaited(
      Future<void>.delayed(const Duration(seconds: 8), neural.backfill),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(services.db),
        authProvider.overrideWithValue(services.auth),
        boardsRepositoryProvider.overrideWithValue(services.boards),
        mediaStoreProvider.overrideWithValue(services.media),
        speechProvider.overrideWithValue(services.speech),
        neuralVoiceProvider.overrideWithValue(services.neural),
      ],
      child: const PranchasApp(),
    ),
  );
}
