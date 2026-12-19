import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../domain/board.dart';
import '../../domain/board_card.dart';
import 'board_card_tile.dart';
import 'board_grid.dart';

/// Cores de fundo inspiradas na chave de Fitzgerald, comum em pranchas:
/// pessoas, ações, descrições, substantivos, social, negação.
const cardColors = <String?>[
  null,
  'FFFFE082',
  'FFA5D6A7',
  'FF90CAF9',
  'FFFFCC80',
  'FFF48FB1',
  'FFEF9A9A',
];

Future<void> showCardEditor(
  BuildContext context, {
  required String boardId,
  BoardCard? card,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CardEditorSheet(boardId: boardId, card: card),
  );
}

class CardEditorSheet extends ConsumerStatefulWidget {
  const CardEditorSheet({super.key, required this.boardId, this.card});

  final String boardId;
  final BoardCard? card;

  @override
  ConsumerState<CardEditorSheet> createState() => _CardEditorSheetState();
}

class _CardEditorSheetState extends ConsumerState<CardEditorSheet> {
  late final _label = TextEditingController(text: widget.card?.label);
  late final _speech = TextEditingController(text: widget.card?.speechText);
  late String? _color = widget.card?.color;
  late ImageFit _fit = widget.card?.imageFit ?? ImageFit.cover;
  Uint8List? _newImage;
  String _newImageType = 'image/jpeg';
  bool _saving = false;

  bool get _isNew => widget.card == null;

  @override
  void dispose() {
    _label.dispose();
    _speech.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _newImage = bytes;
      _newImageType = file.mimeType ?? 'image/jpeg';
    });
  }

  Future<void> _preview() {
    final text = _speech.text.trim().isEmpty ? _label.text : _speech.text;
    return ref.read(speechProvider).say(text);
  }

  Future<void> _save() async {
    if (_label.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final repo = ref.read(boardsRepositoryProvider);
    final cardId = _isNew
        ? await repo.createCard(
            boardId: widget.boardId,
            label: _label.text,
            speechText: _speech.text,
            color: _color,
            imageFit: _fit,
          )
        : widget.card!.id;
    if (!_isNew) {
      await repo.updateCard(
        cardId,
        label: _label.text,
        speechText: _speech.text,
        color: _color,
        imageFit: _fit,
      );
    }
    final image = _newImage;
    if (image != null) {
      await repo.setCardImage(cardId, image, mediaType: _newImageType);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await ref.read(boardsRepositoryProvider).deleteCard(widget.card!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final existingImageId = widget.card?.imageId;
    final hasImage = _newImage != null || existingImageId != null;
    final board = ref.watch(boardProvider(widget.boardId)).value;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _ImageSlot(
                bytes: _newImage,
                existingImageId: existingImageId,
                onTap: _pickImage,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    TextField(
                      controller: _label,
                      autofocus: _isNew,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Palavra'),
                    ),
                    TextField(
                      controller: _speech,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Fala'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasImage) ...[
            SegmentedButton<ImageFit>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ImageFit.cover, label: Text('Preencher')),
                ButtonSegment(value: ImageFit.contain, label: Text('Inteira')),
              ],
              selected: {_fit},
              onSelectionChanged: (v) => setState(() => _fit = v.first),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            _fit == ImageFit.cover
                ? _sizeHint(context, board)
                : 'A imagem aparece inteira, com sobra nas bordas.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            children: [
              for (final c in cardColors)
                _ColorDot(
                  color: c == null
                      ? scheme.surfaceContainerHigh
                      : Color(int.parse(c, radix: 16)),
                  selected: c == _color,
                  onTap: () => setState(() => _color = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                tooltip: 'Ouvir',
                onPressed: _preview,
                icon: const AppIcon(AppIcons.volume),
              ),
              if (!_isNew)
                IconButton(
                  tooltip: 'Apagar',
                  onPressed: _saving ? null : _delete,
                  icon: AppIcon(AppIcons.trash, color: scheme.error),
                ),
              const Spacer(),
              FilledIconAction(
                icon: AppIcons.check,
                tooltip: 'Salvar',
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sugere o tamanho de foto que preenche o topo do card sem cortes,
/// a partir da grade da prancha e da tela deste aparelho.
String _sizeHint(BuildContext context, Board? board) {
  final media = MediaQuery.of(context);
  final area = Size(
    media.size.width,
    media.size.height - media.padding.top - 56,
  );
  final cell = BoardGrid.cellSize(
    area,
    board?.gridColumns ?? Board.defaultColumns,
    board?.gridRows ?? Board.defaultRows,
  );
  final top = BoardCardTile.coverArea(cell);
  final ratio = top.width / top.height;
  int even(double v) => (v / 8).round() * 8;
  final (w, h) = ratio >= 1
      ? (1024, even(1024 / ratio))
      : (even(1024 * ratio), 1024);
  return 'Foto ideal nesta prancha: $w x $h px. '
      'Fora dessa proporção, as bordas são cortadas.';
}

class _ImageSlot extends ConsumerWidget {
  const _ImageSlot({
    required this.bytes,
    required this.existingImageId,
    required this.onTap,
  });

  final Uint8List? bytes;
  final String? existingImageId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final shown =
        bytes ??
        (existingImageId == null
            ? null
            : ref.watch(mediaBytesProvider(existingImageId!)).value);

    return Tooltip(
      message: 'Imagem',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
          ),
          child: shown == null
              ? Center(
                  child: AppIcon(AppIcons.imagePlus, color: scheme.outline),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.memory(shown, fit: BoxFit.cover),
                ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkResponse(
      onTap: onTap,
      radius: 24,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
      ),
    );
  }
}
