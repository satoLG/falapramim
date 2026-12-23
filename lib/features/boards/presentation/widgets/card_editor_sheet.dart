import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../../../core/ui/app_icon.dart';
import '../../../../core/ui/mascot.dart';
import '../../../../core/ui/mascot_help.dart';
import '../../../../core/ui/motion.dart';
import '../../../audio/card_audio_recorder.dart';
import '../../../gaze/gaze_settings.dart';
import '../../../images/background_remover.dart';
import '../../../speech/speech_service.dart';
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
    builder: (_) => SingleChildScrollView(
      child: CardEditorSheet(boardId: boardId, card: card),
    ),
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

  // Retoques da imagem (tirar fundo, aquarela). A imagem de antes do
  // primeiro retoque fica guardada para desfazer (nula quando era a já
  // salva no card).
  String? _touchBusy;
  bool _cut = false;
  bool _drawn = false;
  bool _touched = false;
  Uint8List? _original;
  String _originalType = 'image/jpeg';
  ImageFit _originalFit = ImageFit.cover;
  String? _touchMessage;

  // Gravação de voz própria do card.
  CardAudioRecorder? _recorder;
  Timer? _ticker;
  bool _recording = false;
  bool _stopping = false;
  Duration _elapsed = Duration.zero;
  Uint8List? _newAudio;
  String _newAudioType = 'audio/mp4';
  bool _removeAudio = false;
  String? _micError;

  bool get _hasSavedAudio =>
      widget.card?.audioId != null && !_removeAudio && _newAudio == null;
  bool get _hasAudio => _newAudio != null || _hasSavedAudio;

  bool get _isNew => widget.card == null;

  @override
  void dispose() {
    _ticker?.cancel();
    final recorder = _recorder;
    if (recorder != null) {
      if (_recording) unawaited(recorder.cancel());
      unawaited(recorder.dispose());
    }
    _label.dispose();
    _speech.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final recorder = _recorder ??= CardAudioRecorder();
    setState(() => _micError = null);
    final bool started;
    try {
      started = await recorder.start();
    } catch (_) {
      if (mounted) setState(() => _micError = 'Não deu para gravar aqui.');
      return;
    }
    if (!mounted) return;
    if (!started) {
      setState(() => _micError = 'Sem acesso ao microfone.');
      return;
    }
    setState(() {
      _recording = true;
      _elapsed = Duration.zero;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(milliseconds: 100));
      if (_elapsed >= CardAudioRecorder.maxDuration) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    if (_stopping || !_recording) return;
    _stopping = true;
    _ticker?.cancel();
    final clip = await _recorder?.stop();
    _stopping = false;
    if (!mounted) return;
    setState(() {
      _recording = false;
      if (clip != null) {
        _newAudio = clip.bytes;
        _newAudioType = clip.mimeType;
        _removeAudio = false;
      }
    });
  }

  void _deleteAudio() => setState(() {
    _newAudio = null;
    _removeAudio = true;
  });

  Future<void> _playAudio() {
    final speech = ref.read(speechProvider);
    final fresh = _newAudio;
    if (fresh != null) return speech.playBytes(fresh);
    return speech.playSaved(widget.card!.audioId!, fallback: _label.text);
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
      _cut = false;
      _drawn = false;
      _touched = false;
      _touchMessage = null;
    });
  }

  Future<Uint8List?> _currentImage() async {
    final existingId = widget.card?.imageId;
    return _newImage ??
        (existingId == null
            ? null
            : await ref.read(mediaBytesProvider(existingId).future));
  }

  /// Aplica um retoque na imagem atual. [run] devolve a imagem nova e o
  /// tipo, ou nulo com [failMessage]. Se [run] der erro, a mensagem vem de
  /// [errorMessage] (ou [failMessage], sem ele).
  Future<void> _touchUp({
    required String busy,
    required String failMessage,
    String Function(Object error)? errorMessage,
    required Future<({Uint8List bytes, String type})?> Function(Uint8List) run,
    required void Function() onDone,
  }) async {
    final source = await _currentImage();
    if (source == null || !mounted) return;
    setState(() {
      _touchBusy = busy;
      _touchMessage = null;
    });
    ({Uint8List bytes, String type})? result;
    Object? error;
    try {
      result = await run(source);
    } catch (e) {
      debugPrint('Retoque da imagem falhou: $e');
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _touchBusy = null;
      if (result == null) {
        _touchMessage = error == null
            ? failMessage
            : errorMessage?.call(error) ?? failMessage;
        return;
      }
      if (!_touched) {
        _original = _newImage;
        _originalType = _newImageType;
        _originalFit = _fit;
        _touched = true;
      }
      _newImage = result.bytes;
      _newImageType = result.type;
      onDone();
    });
  }

  Future<void> _cutBackground() => _touchUp(
    busy: 'Tirando o fundo…',
    failMessage: 'Não deu para achar o objeto principal desta imagem.',
    errorMessage: cutErrorMessage,
    run: (image) async {
      final png = await BackgroundRemover.instance.remove(image);
      return png == null ? null : (bytes: png, type: 'image/png');
    },
    onDone: () {
      _cut = true;
      // Sem fundo, o objeto aparece inteiro sobre a cor do card.
      _fit = ImageFit.contain;
    },
  );

  Future<void> _makeDrawing() => _touchUp(
    busy: 'Pintando…',
    failMessage: 'Não deu para transformar esta imagem.',
    run: BackgroundRemover.instance.toDrawing,
    onDone: () => _drawn = true,
  );

  void _undoTouchUps() => setState(() {
    _newImage = _original;
    _newImageType = _originalType;
    _fit = _originalFit;
    _cut = false;
    _drawn = false;
    _touched = false;
    _touchMessage = null;
  });

  Future<void> _preview() {
    if (_hasAudio) return _playAudio();
    final text = _speech.text.trim().isEmpty ? _label.text : _speech.text;
    return ref.read(speechProvider).say(text);
  }

  Future<void> _save() async {
    if (_label.text.trim().isEmpty) return;
    if (_recording) await _stopRecording();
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
    if (_isNew) {
      celebrateMascot();
      mascotSay('Card novo na prancha!');
    }
    final image = _newImage;
    if (image != null) {
      await repo.setCardImage(cardId, image, mediaType: _newImageType);
    }
    final audio = _newAudio;
    if (audio != null) {
      await repo.setCardAudio(cardId, audio, mediaType: _newAudioType);
    } else if (_removeAudio && widget.card?.audioId != null) {
      await repo.clearCardAudio(cardId);
    }
    // Fala neural em segundo plano; até chegar, o card usa a voz do aparelho.
    final neural = ref.read(neuralVoiceProvider);
    if (neural != null) unawaited(neural.ensureById(cardId));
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
                contain: _fit == ImageFit.contain,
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
          if (hasImage)
            ValueListenableBuilder<bool>(
              valueListenable: BackgroundRemover.instance.available,
              builder: (context, canCut, _) => _ImageTouchUps(
                busy: _touchBusy,
                message: _touchMessage,
                // Recortar uma aquarela sai mal: depois dela, só desfazer.
                onCut: canCut && !_cut && !_drawn ? _cutBackground : null,
                onDraw: BackgroundRemover.instance.canDraw && !_drawn
                    ? _makeDrawing
                    : null,
                onUndo: _touched ? _undoTouchUps : null,
              ),
            ),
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
                ? _sizeHint(context, board, ref.watch(gazeSettingsProvider).gap)
                : 'A imagem aparece inteira, com sobra nas bordas.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 12),
          _AudioRow(
            recording: _recording,
            elapsed: _elapsed,
            hasAudio: _hasAudio,
            error: _micError,
            onRecord: _startRecording,
            onStop: _stopRecording,
            onPlay: _playAudio,
            onDelete: _deleteAudio,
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
              ValueListenableBuilder<String?>(
                valueListenable: ref.watch(speechProvider).speaking,
                builder: (context, speaking, _) => IconButton(
                  tooltip: 'Ouvir',
                  onPressed: _preview,
                  icon: speaking == SpeechService.previewKey
                      ? const SoundWaves(size: 22)
                      : const AppIcon(AppIcons.volume),
                ),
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

/// Mensagem para um erro do recorte de fundo (diferente de "não achou o
/// objeto"). O recorte marca com `memoria` quando faltou memória mesmo
/// depois de tentar com a imagem menor.
@visibleForTesting
String cutErrorMessage(Object error) => error.toString().contains('memoria')
    ? 'Faltou memória para tirar o fundo. Feche outras abas e tente de novo.'
    : 'Não deu para tirar o fundo agora. Tente de novo.';

/// Sugere o tamanho de foto que preenche o topo do card sem cortes,
/// a partir da grade da prancha e da tela deste aparelho.
String _sizeHint(BuildContext context, Board? board, double gap) {
  final media = MediaQuery.of(context);
  final area = Size(
    media.size.width,
    media.size.height - media.padding.top - 56,
  );
  final cell = BoardGrid.cellSize(
    area,
    board?.gridColumns ?? Board.defaultColumns,
    board?.gridRows ?? Board.defaultRows,
    gap: gap,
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

/// Voz própria do card: gravar (até 10 s), ouvir, regravar ou apagar.
/// Com gravação, o card toca ela no lugar da voz automática.
class _AudioRow extends StatelessWidget {
  const _AudioRow({
    required this.recording,
    required this.elapsed,
    required this.hasAudio,
    required this.error,
    required this.onRecord,
    required this.onStop,
    required this.onPlay,
    required this.onDelete,
  });

  final bool recording;
  final Duration elapsed;
  final bool hasAudio;
  final String? error;
  final VoidCallback onRecord;
  final VoidCallback onStop;
  final VoidCallback onPlay;
  final VoidCallback onDelete;

  static String _clock(Duration d) =>
      '0:${d.inSeconds.clamp(0, 59).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 13);
    final Widget body;
    if (recording) {
      body = Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: scheme.error,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Gravando ${_clock(elapsed)} / '
            '${_clock(CardAudioRecorder.maxDuration)}',
            style: const TextStyle(fontSize: 16),
          ),
          const Spacer(),
          FilledIconAction(
            icon: AppIcons.square,
            tooltip: 'Parar',
            onPressed: onStop,
          ),
        ],
      );
    } else if (hasAudio) {
      body = Row(
        children: [
          const AppIcon(AppIcons.mic),
          const SizedBox(width: 10),
          const Expanded(child: Text('Voz gravada')),
          IconButton(
            tooltip: 'Ouvir gravação',
            onPressed: onPlay,
            icon: const AppIcon(AppIcons.play),
          ),
          IconButton(
            tooltip: 'Gravar de novo',
            onPressed: onRecord,
            icon: const AppIcon(AppIcons.mic),
          ),
          IconButton(
            tooltip: 'Apagar gravação',
            onPressed: onDelete,
            icon: AppIcon(AppIcons.trash, color: scheme.error),
          ),
        ],
      );
    } else {
      body = Row(
        children: [
          OutlinedButton.icon(
            onPressed: onRecord,
            icon: const AppIcon(AppIcons.mic, size: 20),
            label: const Text('Gravar voz'),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Até 10 s. Toca no lugar da voz automática.',
                style: muted),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        body,
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(error!, style: muted.copyWith(color: scheme.error)),
          ),
      ],
    );
  }
}

/// Retoques da imagem: tirar o fundo, deixar com cara de aquarela e
/// desfazer. Só mostra o que está disponível neste aparelho.
class _ImageTouchUps extends StatelessWidget {
  const _ImageTouchUps({
    required this.busy,
    required this.message,
    required this.onCut,
    required this.onDraw,
    required this.onUndo,
  });

  final String? busy;
  final String? message;
  final VoidCallback? onCut;
  final VoidCallback? onDraw;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = busy;
    if (label == null && onCut == null && onDraw == null && onUndo == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(label),
                ],
              ),
            )
          else
            Wrap(
              spacing: 4,
              children: [
                if (onCut != null)
                  TextButton.icon(
                    onPressed: onCut,
                    icon: const AppIcon(AppIcons.scissors, size: 20),
                    label: const Text('Tirar fundo'),
                  ),
                if (onDraw != null)
                  TextButton.icon(
                    onPressed: onDraw,
                    icon: const AppIcon(AppIcons.brush, size: 20),
                    label: const Text('Aquarela'),
                  ),
                if (onUndo != null)
                  TextButton.icon(
                    onPressed: onUndo,
                    icon: const AppIcon(AppIcons.undo, size: 20),
                    label: const Text('Desfazer'),
                  ),
              ],
            ),
          if (message != null)
            Text(
              message!,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
        ],
      ),
    );
  }
}

class _ImageSlot extends ConsumerWidget {
  const _ImageSlot({
    required this.bytes,
    required this.existingImageId,
    required this.onTap,
    this.contain = false,
  });

  final Uint8List? bytes;
  final String? existingImageId;
  final bool contain;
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
                  child: Image.memory(
                    shown,
                    fit: contain ? BoxFit.contain : BoxFit.cover,
                  ),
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
