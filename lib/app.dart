import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode.dart';
import 'core/ui/doodle_background.dart';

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
    return MaterialApp.router(
      title: 'Fala pra mim',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: _router,
      builder: (context, child) =>
          DoodleBackground(child: child ?? const SizedBox.shrink()),
    );
  }
}
