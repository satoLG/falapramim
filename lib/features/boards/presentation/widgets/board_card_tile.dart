import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../../../core/ui/motion.dart';
import '../../../gaze/dwell.dart';
import '../../domain/board_card.dart';

/// Um card da prancha.
///
/// Critérios fixos (ver CLAUDE.md, "Card da prancha"):
/// 1. A imagem é o maior elemento e fica em cima. Por padrão preenche o
///    topo inteiro do card ([ImageFit.cover]); o card pode pedir a imagem
///    inteira ([ImageFit.contain]).
/// 2. A palavra fica embaixo, em fonte grande.
/// 3. A palavra nunca quebra linha: se não couber, a fonte diminui.
class BoardCardTile extends StatelessWidget {
  const BoardCardTile({
    super.key,
    required this.card,
    required this.onTap,
    this.editing = false,
    this.speaking = false,
    this.dwellProgress,
  });

  final BoardCard card;
  final VoidCallback onTap;
  final bool editing;

  /// A fala deste card está tocando: borda destacada e ondas de som.
  final bool speaking;

  /// Progresso da seleção por permanência (anel no meio do card).
  final Animation<double>? dwellProgress;

  /// Fração da altura do card reservada para a palavra.
  static const labelFraction = 0.22;

  static double _padding(double height) => (height * 0.05).clamp(6.0, 16.0);
  static double _labelHeight(double height) =>
      (height * labelFraction).clamp(24.0, 120.0);

  /// Tamanho da área da imagem num card de [cell], quando ela preenche o
  /// topo. Serve para sugerir a melhor proporção de foto.
  static Size coverArea(Size cell) {
    final p = _padding(cell.height);
    final h = cell.height - p * 1.6 - _labelHeight(cell.height);
    return Size(cell.width, h.clamp(1.0, cell.height));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colorValue = card.colorValue;
    final background = colorValue != null
        ? Color(colorValue)
        : scheme.surfaceContainerHigh;
    final foreground = colorValue == null
        ? scheme.onSurface
        : ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : const Color(0xFF1A1A1A);

    // O rótulo e a ação de toque servem ao VoiceOver e ao "Ajustar ao item"
    // do Rastreamento Ocular, que acha cada card pela acessibilidade.
    return Semantics(
      button: true,
      label: card.spokenText,
      onTap: onTap,
      excludeSemantics: true,
      child: Card(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: speaking
              ? BorderSide(color: scheme.primary, width: 3)
              : editing
              ? BorderSide(color: scheme.outline, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, box) {
              final height = box.maxHeight;
              final padding = _padding(height);
              final labelHeight = _labelHeight(height);
              final imageId = card.imageId;
              final cover = imageId != null && card.imageFit == ImageFit.cover;
              return Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: cover
                            // Preenche o topo de ponta a ponta; o card
                            // arredonda os cantos de cima.
                            ? CardImage(mediaId: imageId, fit: BoxFit.cover)
                            : Padding(
                                padding: EdgeInsets.fromLTRB(
                                  padding,
                                  padding,
                                  padding,
                                  0,
                                ),
                                child: imageId != null
                                    ? CardImage(mediaId: imageId)
                                    : _Initial(
                                        label: card.label,
                                        color: foreground,
                                      ),
                              ),
                      ),
                      SizedBox(height: padding * 0.6),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: padding),
                        child: SizedBox(
                          height: labelHeight,
                          child: CardLabel(
                            text: card.label,
                            fontSize: labelHeight * 0.78,
                            color: foreground,
                          ),
                        ),
                      ),
                      SizedBox(height: padding),
                    ],
                  ),
                  if (dwellProgress case final progress?)
                    Positioned.fill(
                      child: FractionallySizedBox(
                        widthFactor: 0.6,
                        heightFactor: 0.6,
                        child: DwellRing(
                          progress: progress,
                          color: scheme.primary,
                          strokeWidth: (height * 0.04).clamp(4.0, 12.0),
                          backdrop: scheme.surface.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  if (editing)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _EditBadge(scheme: scheme),
                    ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: child,
                      ),
                      child: speaking
                          ? _SpeakingBadge(scheme: scheme)
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A palavra do card: sempre numa linha só. Se não couber na largura,
/// encolhe a fonte em vez de quebrar ou cortar.
class CardLabel extends StatelessWidget {
  const CardLabel({
    super.key,
    required this.text,
    required this.fontSize,
    required this.color,
  });

  final String text;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// Imagem do card. Com [BoxFit.cover] preenche a área toda (cortando o que
/// sobra); com [BoxFit.contain] aparece inteira, de cantos arredondados.
class CardImage extends ConsumerWidget {
  const CardImage({super.key, required this.mediaId, this.fit = BoxFit.contain});

  final String mediaId;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(mediaId)).value;
    final radius = fit == BoxFit.cover ? 0.0 : 14.0;
    if (bytes == null) return ImagePlaceholder(borderRadius: radius);
    // Decodifica no tamanho em que aparece, não no da foto original: menos
    // trabalho e memória, e a grade abre sem engasgar.
    return LayoutBuilder(
      builder: (context, box) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final width = box.maxWidth.isFinite
            ? (box.maxWidth * dpr).round().clamp(64, 1280)
            : null;
        return _image(bytes, width);
      },
    );
  }

  Widget _image(Uint8List bytes, int? cacheWidth) {
    final image = Image.memory(
      bytes,
      cacheWidth: cacheWidth,
      fit: fit,
      gaplessPlayback: true,
      width: double.infinity,
      height: double.infinity,
      // A imagem aparece suavemente quando termina de decodificar.
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          child: child,
        );
      },
    );
    if (fit == BoxFit.cover) return image;
    return ClipRRect(borderRadius: BorderRadius.circular(14), child: image);
  }
}

/// Sem imagem: a inicial da palavra ocupa o lugar dela, discreta.
class _Initial extends StatelessWidget {
  const _Initial({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();
    return FittedBox(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          trimmed.characters.first.toUpperCase(),
          style: TextStyle(
            fontSize: 96,
            fontWeight: FontWeight.w300,
            color: color.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _EditBadge extends StatelessWidget {
  const _EditBadge({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: scheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.outlineVariant),
      ),
      alignment: Alignment.center,
      child: AppIcon(AppIcons.pencil, size: 16, color: scheme.onSurface),
    );
  }
}

class _SpeakingBadge extends StatelessWidget {
  const _SpeakingBadge({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: SoundWaves(size: 18, color: scheme.onPrimary),
    );
  }
}
