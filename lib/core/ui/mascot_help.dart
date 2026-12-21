import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/env.dart';
import '../providers.dart';
import 'app_icon.dart';
import 'mascot.dart';

/// Telas que o balãozinho sabe explicar.
enum HelpTopic { home, board, boardEditing }

/// Largura do espaço do balãozinho no começo da barra de cima. Igual em
/// todas as telas, para ele ficar exatamente no mesmo lugar.
const mascotLeadingWidth = 12.0 + 56 + 4;

/// O balãozinho na posição fixa do canto de cima, à esquerda (use como
/// `leading` da AppBar, com `leadingWidth: mascotLeadingWidth`).
class MascotLeading extends StatelessWidget {
  const MascotLeading({super.key, required this.topic});

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12, right: 4),
    child: Center(child: MascotHelpButton(topic: topic)),
  );
}

/// Uma fala rápida do balãozinho.
class MascotLine {
  MascotLine(this.text) : at = DateTime.now();
  final String text;
  final DateTime at;
}

/// Última fala pedida. O balãozinho do cabeçalho da tela visível mostra a
/// fala num balão de quadrinho que sai dele e some sozinho.
final mascotLines = ValueNotifier<MascotLine?>(null);

/// Faz o balãozinho comentar algo rápido, em situações que pedem.
void mascotSay(String text) => mascotLines.value = MascotLine(text);

/// O balãozinho fixo no canto de cima, à esquerda, em todas as telas. Fala
/// junto com os cards, olha para cima quando sincroniza, comenta com falas
/// rápidas ([mascotSay]) e, ao ser tocado, explica a tela em que a pessoa
/// está. Um [Hero] o mantém parado no mesmo lugar quando a tela muda.
class MascotHelpButton extends ConsumerStatefulWidget {
  const MascotHelpButton({super.key, required this.topic, this.size = 56});

  final HelpTopic topic;
  final double size;

  @override
  ConsumerState<MascotHelpButton> createState() => _MascotHelpButtonState();
}

class _MascotHelpButtonState extends ConsumerState<MascotHelpButton>
    with SingleTickerProviderStateMixin {
  final _link = LayerLink();
  final _portal = OverlayPortalController();
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 180),
  );
  Timer? _hide;
  String _text = '';

  @override
  void initState() {
    super.initState();
    mascotLines.addListener(_onLine);
    // Fala pedida logo antes desta tela abrir (ex.: prancha recém-criada).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final line = mascotLines.value;
      if (line != null &&
          DateTime.now().difference(line.at) < const Duration(seconds: 2)) {
        _onLine();
      }
    });
  }

  void _onLine() {
    final line = mascotLines.value;
    // Só o balão da tela que está à vista fala (as de baixo ficam com o
    // TickerMode desligado).
    if (line == null || !mounted || !TickerMode.getNotifier(context).value) {
      return;
    }
    setState(() => _text = line.text);
    _portal.show();
    _pop.forward(from: 0);
    _hide?.cancel();
    final ms = (1600 + line.text.length * 55).clamp(2400, 5500);
    _hide = Timer(Duration(milliseconds: ms), _dismiss);
  }

  Future<void> _dismiss() async {
    _hide?.cancel();
    if (!mounted || !_portal.isShowing) return;
    await _pop.reverse();
    if (mounted) setState(_portal.hide);
  }

  @override
  void dispose() {
    mascotLines.removeListener(_onLine);
    _hide?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final speaking = ref.watch(speechProvider).speaking;
    final status = Env.hasBackend ? ref.watch(syncStatusProvider).value : null;
    final syncing = status != null && (status.uploading || status.downloading);
    final size = widget.size;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomLeft,
          offset: Offset(size * 0.18, 2),
          child: Align(
            alignment: Alignment.topLeft,
            child: _SpeechBubble(
              text: _text,
              animation: _pop,
              onTap: _dismiss,
            ),
          ),
        ),
        child: Tooltip(
            message: 'Ajuda',
            child: Semantics(
              button: true,
              label: 'Ajuda sobre esta tela',
              child: InkResponse(
                radius: size * 0.6,
                onTap: () {
                  _dismiss();
                  celebrateMascot();
                  showHelpSheet(context, widget.topic);
                },
                // Só o desenho voa no Hero (o toque precisa de um Material
                // em volta, que não existe durante o voo).
                child: Hero(
                  tag: 'mascote',
                  child: ValueListenableBuilder<String?>(
                    valueListenable: speaking,
                    builder: (context, key, _) => AnimatedBuilder(
                      animation: _pop,
                      builder: (context, _) => Mascot(
                        size: size,
                        talking: key != null ||
                            _pop.status == AnimationStatus.forward ||
                            (_pop.isCompleted && _hide?.isActive == true),
                        syncing: syncing,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ),
    );
  }
}

/// Balão de quadrinho com a fala, saindo de baixo do balãozinho.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({
    required this.text,
    required this.animation,
    required this.onTap,
  });

  final String text;
  final Animation<double> animation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final curve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: 0.4, end: 1.0).animate(curve),
        alignment: const Alignment(-0.85, -1),
        child: Semantics(
          liveRegion: true,
          child: GestureDetector(
            onTap: onTap,
            child: CustomPaint(
              painter: _BubblePainter(
                fill: scheme.surfaceContainerLowest,
                ink: scheme.onSurface,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: (width - 48).clamp(160, 340)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                  child: Text(
                    text,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contorno do balão de fala: caixa arredondada com a pontinha para cima,
/// apontando para o balãozinho.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({required this.fill, required this.ink});

  final Color fill;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    const tip = 10.0;
    const r = 16.0;
    final body = RRect.fromLTRBR(0, tip, size.width, size.height, const Radius.circular(r));
    final path = Path()
      ..addRRect(body)
      ..moveTo(18, tip + 1)
      ..lineTo(24, 0)
      ..lineTo(36, tip + 1)
      ..close();
    final outline = Path.combine(PathOperation.union, Path()..addRRect(body),
        Path()..moveTo(18, tip + 1)..lineTo(24, 0)..lineTo(36, tip + 1)..close());
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(outline, Paint()..color = fill);
    canvas.drawPath(
      outline,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.fill != fill || old.ink != ink;
}

class _Tip {
  const _Tip(this.text, [this.icon]);
  final String text;
  final AppIcons? icon;
}

const _intro = {
  HelpTopic.home: 'Aqui ficam suas pranchas.',
  HelpTopic.board: 'Esta é uma prancha.',
  HelpTopic.boardEditing: 'Você está editando a prancha.',
};

const _tips = {
  HelpTopic.home: [
    _Tip('Toque numa prancha para abrir.'),
    _Tip('Crie uma prancha nova.', AppIcons.plus),
    _Tip('Mude nome e símbolo ou apague a prancha. Segurar a prancha '
        'também abre essas opções.', AppIcons.moreVertical),
    _Tip('A nuvem mostra se tudo já foi salvo e está igual nos outros '
        'aparelhos.', AppIcons.cloud),
    _Tip('Escolha a voz e a velocidade da fala.', AppIcons.voice),
    _Tip('Troque entre tema claro e escuro.', AppIcons.sun),
  ],
  HelpTopic.board: [
    _Tip('Toque num card e eu falo a palavra.'),
    _Tip('Edite a prancha: cards, fotos, palavras e grade.', AppIcons.pencil),
    _Tip('A nuvem mostra se tudo já foi salvo.', AppIcons.cloud),
    _Tip('Volte para suas pranchas.', AppIcons.arrowLeft),
  ],
  HelpTopic.boardEditing: [
    _Tip('Toque num card para mudar foto, palavra, cor ou voz gravada.'),
    _Tip('Adicione um card.', AppIcons.plus),
    _Tip('Ajuste a grade: quantos cards por linha e coluna e onde '
        'ficam.', AppIcons.sliders),
    _Tip('Termine a edição.', AppIcons.check),
  ],
};

Future<void> showHelpSheet(BuildContext context, HelpTopic topic) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_intro[topic]!, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final tip in _tips[topic]!)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                        dimension: 28,
                        child: tip.icon == null
                            ? null
                            : AppIcon(tip.icon!, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(tip.text, style: theme.textTheme.bodyLarge),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
