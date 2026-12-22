import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Ícones de ação do app, desenhados em SVG (`assets/icons`).
///
/// Todo ícone de ação usa [AppIcon]; nada de `Icons.*` nem emoji.
enum AppIcons {
  plus,
  check,
  close,
  arrowLeft,
  pencil,
  trash,
  volume,
  image,
  imagePlus,
  logIn,
  logOut,
  cloud,
  cloudOff,
  cloudAlert,
  refresh,
  sliders,
  moreVertical,
  minus,
  sun,
  moon,
  alignXStart,
  alignXCenter,
  alignXEnd,
  alignYStart,
  alignYCenter,
  alignYEnd,
  mic,
  square,
  play,
  scissors,
  undo,
  brush,
  voice,
  eye;

  String get asset => 'assets/icons/$name.svg';
}

/// Desenha um [AppIcons] com o tamanho e a cor do [IconTheme] em volta,
/// como um `Icon` comum (funciona dentro de IconButton, FAB etc.).
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size, this.color});

  final AppIcons icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    final tint = color ?? theme.color ?? DefaultTextStyle.of(context).style.color;
    return SizedBox.square(
      dimension: side,
      child: SvgPicture.asset(
        icon.asset,
        width: side,
        height: side,
        colorFilter: tint == null
            ? null
            : ColorFilter.mode(tint, BlendMode.srcIn),
      ),
    );
  }
}

/// Botão de ação principal: fundo cheio e ícone com a cor de contraste do
/// fundo, nos dois temas. Use no lugar de `IconButton.filled`.
class FilledIconAction extends StatelessWidget {
  const FilledIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final AppIcons icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final disabledBg = scheme.onSurface.withValues(alpha: 0.12);
    final disabledFg = scheme.onSurface.withValues(alpha: 0.38);
    return IconButton.filled(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        disabledBackgroundColor: disabledBg,
        disabledForegroundColor: disabledFg,
      ),
      icon: AppIcon(icon, color: enabled ? scheme.onPrimary : disabledFg),
    );
  }
}
