import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/app_icon.dart';

/// Preferências do aparelho. Substituído em `main.dart`; nulo nos testes.
final sharedPreferencesProvider = Provider<SharedPreferences?>((_) => null);

/// Tema escolhido: automático (segue o sistema), claro ou escuro.
/// Fica salvo só neste aparelho.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider)?.getString(_key);
    return ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  /// Automático → claro → escuro → automático.
  void cycle() {
    final next = switch (state) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    state = next;
    ref.read(sharedPreferencesProvider)?.setString(_key, next.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// Botão da barra que alterna o tema.
class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final (AppIcons icon, String label) = switch (mode) {
      ThemeMode.system => (AppIcons.contrast, 'Tema automático'),
      ThemeMode.light => (AppIcons.sun, 'Tema claro'),
      ThemeMode.dark => (AppIcons.moon, 'Tema escuro'),
    };
    return IconButton(
      tooltip: label,
      onPressed: ref.read(themeModeProvider.notifier).cycle,
      icon: AppIcon(icon),
    );
  }
}
