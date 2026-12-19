import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/app_icon.dart';

/// Preferências do aparelho. Substituído em `main.dart`; nulo nos testes.
final sharedPreferencesProvider = Provider<SharedPreferences?>((_) => null);

/// Tema claro ou escuro. Até a pessoa escolher, segue o tema do aparelho.
/// A escolha fica salva só neste aparelho.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider)?.getString(_key);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// Troca para o tema oposto ao que está na tela agora.
  void toggle(Brightness current) {
    final next = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    ref.read(sharedPreferencesProvider)?.setString(_key, next.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// Botão da barra que alterna entre claro e escuro. Mostra o tema para o
/// qual vai trocar.
class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Tema claro' : 'Tema escuro',
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(brightness),
      icon: AppIcon(dark ? AppIcons.sun : AppIcons.moon),
    );
  }
}
