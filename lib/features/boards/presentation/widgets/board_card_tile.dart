import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../domain/board_card.dart';

/// Um card na grade: imagem em cima, palavra embaixo.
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colorValue = card.colorValue;
    final background = colorValue != null
        ? Color(colorValue)
        : scheme.surfaceContainerHigh;
    final foreground =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Semantics(
      button: true,
      label: card.spokenText,
      child: Card(
        color: background,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Expanded(
                      child: card.imageId != null
                          ? _CardImage(mediaId: card.imageId!)
                          : Center(
                              child: Text(
                                _initial(card.label),
                                style: theme.textTheme.displaySmall?.copyWith(
                                  color: foreground,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      card.label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (editing)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(Icons.edit_rounded, size: 18, color: foreground),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _initial(String label) {
    final trimmed = label.trim();
    return trimmed.isEmpty ? '' : trimmed.characters.first.toUpperCase();
  }
}

class _CardImage extends ConsumerWidget {
  const _CardImage({required this.mediaId});

  final String mediaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(mediaId)).value;
    if (bytes == null) {
      return Center(
        child: Icon(
          Icons.image_outlined,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
    );
  }
}
