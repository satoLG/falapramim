import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode.dart';
import 'core/ui/doodle_background.dart';
import 'core/ui/mascot_help.dart';
import 'features/gaze/gaze_controls.dart';
import 'features/gaze/gaze_settings.dart';

class PranchasApp extends ConsumerStatefulWidget {
  const PranchasApp({super.key});

  @override
  ConsumerState<PranchasApp> createState() => _PranchasAppState();
}

class _PranchasAppState extends ConsumerState<PranchasApp> {
  late final GoRouter _router = createRouter(ref.read(authProvider));

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gaze = ref.watch(gazeSettingsProvider.select((s) => s.tracking));
    return MaterialApp.router(
      title: 'Fala pra mim',
      debugShowCheckedModeBanner: false,
      theme: gaze ? AppTheme.forGaze(AppTheme.light()) : AppTheme.light(),
      darkTheme: gaze ? AppTheme.forGaze(AppTheme.dark()) : AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: _router,
      // O balãozinho fica fora das rotas, por cima de tudo: parado no mesmo
      // lugar enquanto as telas trocam embaixo dele.
      builder: (context, child) => GazeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DoodleBackground(child: child ?? const SizedBox.shrink()),
            MascotHost(router: _router),
          ],
        ),
      ),
    );
  }
}
