import 'package:material_ui/material_ui.dart';

/// Tema neutro: tons de cinza, sem cor de marca. A cor no app fica para o
/// que a pessoa escolhe (imagens e cores dos cards).
abstract final class AppTheme {
  static const _seed = Color(0xFF707070);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  /// Lado dos botões de ícone no rastreio ocular.
  static const gazeButtonSize = 64.0;

  /// Rastreio ocular: botões de ícone, botão flutuante e ícones da barra
  /// maiores, para o olhar parar neles sem escorregar para o lado.
  static ThemeData forGaze(ThemeData base) {
    const icon = 32.0;
    final bar = base.appBarTheme;
    return base.copyWith(
      appBarTheme: bar.copyWith(
        iconTheme: bar.iconTheme?.copyWith(size: icon),
        actionsIconTheme: bar.actionsIconTheme?.copyWith(size: icon),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(gazeButtonSize),
          iconSize: icon,
          padding: const EdgeInsets.all(14),
        ),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        sizeConstraints: const BoxConstraints.tightFor(width: 88, height: 88),
        iconSize: 40,
      ),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final mono = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    );
    // Tema claro cor de papel: off-white levemente quente.
    final scheme = brightness == Brightness.light
        ? mono.copyWith(
            surface: const Color(0xFFF6F2EA),
            surfaceContainerLowest: const Color(0xFFFCFAF6),
            surfaceContainerLow: const Color(0xFFF2EEE5),
            surfaceContainer: const Color(0xFFEDE8DE),
            surfaceContainerHigh: const Color(0xFFE8E2D7),
            surfaceContainerHighest: const Color(0xFFE2DCD0),
          )
        : mono;
    // Literata no texto e Fraunces nos títulos: as fontes do site ABE,
    // embutidas em assets/fonts.
    final base = ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: 'Literata',
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    TextStyle? heading(TextStyle? s) =>
        s?.copyWith(fontFamily: 'Fraunces', fontWeight: FontWeight.w600);
    final textTheme = base.copyWith(
      displayLarge: heading(base.displayLarge),
      displayMedium: heading(base.displayMedium),
      displaySmall: heading(base.displaySmall),
      headlineLarge: heading(base.headlineLarge),
      headlineMedium: heading(base.headlineMedium),
      headlineSmall: heading(base.headlineSmall),
      titleLarge: heading(base.titleLarge),
    );
    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Literata',
      textTheme: textTheme,
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      // Troca de tela em dois tempos: a tela de saída some antes de a nova
      // aparecer, sem as duas barras de cima por cima uma da outra.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: _FadeThroughTransitionsBuilder(),
        },
      ),
      // O fundo (papel + rabiscos) vem do DoodleBackground, atrás de tudo.
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        // Barra mais alta e ícones maiores: fáceis de ver e de tocar.
        toolbarHeight: 72, // appBarHeight, em mascot_help.dart
        iconTheme: IconThemeData(color: scheme.onSurface, size: 28),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 28),
        // Transparente sobre os rabiscos; cor cheia quando algo rola por baixo.
        backgroundColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.scrolledUnder)
              ? scheme.surface
              : Colors.transparent,
        ),
        foregroundColor: scheme.onSurface,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Fraunces',
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
          // Espaço igual acima e abaixo da letra: o nome fica no meio da
          // barra, na linha dos ícones.
          height: 1.2,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: scheme.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: const CircleBorder(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        showDragHandle: true,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}

/// A tela que sai some primeiro (35% do tempo) e só então a nova aparece,
/// com um leve zoom. Na volta, o contrário.
class _FadeThroughTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeThroughTransitionsBuilder();

  static const _split = 0.35;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enter = CurvedAnimation(
      parent: animation,
      curve: const Interval(_split, 1, curve: Curves.easeOut),
    );
    final leave = CurvedAnimation(
      parent: secondaryAnimation,
      curve: const Interval(0, _split, curve: Curves.easeIn),
    );
    return FadeTransition(
      opacity: ReverseAnimation(leave),
      child: FadeTransition(
        opacity: enter,
        child: ScaleTransition(
          scale: Tween(begin: 0.97, end: 1.0).animate(enter),
          child: child,
        ),
      ),
    );
  }
}
