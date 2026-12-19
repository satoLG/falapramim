import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../domain/board_card.dart';

/// Um card da prancha.
///
/// Critérios fixos (ver CLAUDE.md, "Card da prancha"):
/// 1. A imagem é o maior elemento e fica em cima.
/// 2. A palavra fica embaixo, em fonte grande.
/// 3. A palavra nunca quebra linha: se não couber, a fonte diminui.
class BoardCardTile extends StatelessWidget {
  const BoardCardTile({
    super.key,
    required this.card,
    required this.onTap,
    this.editing = false,
  });

  final BoardCard card;
  final VoidCallback onTap;
  final bool editing;

  /// Fração da altura do card reservada para a palavra.
  static const labelFraction = 0.22;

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

    return Semantics(
      button: true,
      label: card.spokenText,
      excludeSemantics: true,
      child: Card(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: editing
              ? BorderSide(color: scheme.outline, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, box) {
              final height = box.maxHeight;
              final padding = (height * 0.05).clamp(6.0, 16.0);
              final labelHeight = (height * labelFraction).clamp(24.0, 120.0);
              return Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: card.imageId != null
                              ? CardImage(mediaId: card.imageId!)
                              : _Initial(label: card.label, color: foreground),
                        ),
                        SizedBox(height: padding * 0.6),
                        SizedBox(
                          height: labelHeight,
                          child: CardLabel(
                            text: card.label,
                            fontSize: labelHeight * 0.78,
                            color: foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (editing)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _EditBadge(scheme: scheme),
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

/// Imagem do card, inteira (sem cortar) e ocupando o espaço disponível.
class CardImage extends ConsumerWidget {
  const CardImage({super.key, required this.mediaId});

  final String mediaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(mediaId)).value;
    if (bytes == null) {
      return Center(
        child: AppIcon(
          AppIcons.image,
          size: 32,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
    );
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
