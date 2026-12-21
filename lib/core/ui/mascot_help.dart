import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../config/env.dart';
import '../providers.dart';
import 'app_icon.dart';
import 'mascot.dart';

/// Telas que o balãozinho sabe explicar.
enum HelpTopic { home, board, boardEditing }

/// Altura da barra de cima em todas as telas.
const appBarHeight = 72.0;

/// Largura reservada para o balãozinho no começo da barra de cima. Igual
/// em todas as telas.
const mascotLeadingWidth = 72.0;

/// Espaço vazio no lugar do balãozinho na barra de cima (use como
/// `leading` da AppBar, com `leadingWidth: mascotLeadingWidth`). O
/// balãozinho de verdade fica por cima de todas as telas ([MascotHost]),
/// então não pisca nem se mexe quando a tela muda.
class MascotSlot extends StatelessWidget {
  const MascotSlot({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: mascotLeadingWidth);
}

/// Se a prancha aberta está no modo de edição (muda a ajuda do balãozinho).
bool mascotBoardEditing = false;

/// Uma fala rápida do balãozinho.
class MascotLine {
  MascotLine(this.text) : at = DateTime.now();
  final String text;
  final DateTime at;
}

/// Última fala pedida. O balãozinho mostra a fala num balão de quadrinho
/// que sai dele e some sozinho.
final mascotLines = ValueNotifier<MascotLine?>(null);

/// Faz o balãozinho comentar algo rápido, em situações que pedem.
void mascotSay(String text) => mascotLines.value = MascotLine(text);

/// Observa a navegação: com uma folha ou diálogo aberto o balãozinho sai de
/// cena (ele fica por cima de tudo e ficaria aceso sobre o fundo escuro).
final mascotRouteObserver = _PopupObserver();

class _PopupObserver extends NavigatorObserver {
  final popups = ValueNotifier<int>(0);

  void _change(Route<dynamic>? route, int delta) {
    if (route is PopupRoute) {
      // Fora do quadro atual: a navegação avisa no meio de uma construção.
      final next = (popups.value + delta).clamp(0, 99);
      WidgetsBinding.instance.addPostFrameCallback((_) => popups.value = next);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(route, 1);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(route, -1);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _change(route, -1);
}

/// O balãozinho fixo no canto de cima, à esquerda, por cima de todas as
/// telas depois do login (fica em `MaterialApp.builder`, fora das rotas:
/// a troca de tela não o refaz). Fala junto com os cards, olha para cima
/// quando sincroniza, comenta com falas rápidas ([mascotSay]) e, ao ser
/// tocado, explica a tela em que a pessoa está.
class MascotHost extends ConsumerStatefulWidget {
  const MascotHost({super.key, required this.router});

  final GoRouter router;

  @override
  ConsumerState<MascotHost> createState() => _MascotHostState();
}

class _MascotHostState extends ConsumerState<MascotHost>
    with SingleTickerProviderStateMixin {
  /// Tamanho do quadro do desenho. O balão ocupa 2/3 da largura e fica na
  /// parte de baixo do quadro (em cima ficam as notinhas), por isso o
  /// quadro sobe um pouco para o balão ficar no meio da barra.
  static const _size = 72.0;
  static const _bubbleCenterY = 155 / 240;
  static const _bubbleLeft = 28 / 240;
  static const _bubbleBottom = 227 / 240;

  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 180),
  );
  Timer? _hide;
  String _text = '';
  bool _showing = false;

  GoRouterDelegate get _delegate => widget.router.routerDelegate;

  String get _path => _delegate.currentConfiguration.uri.path;

  bool get _visible => _path == '/' || _path.startsWith('/prancha/');

  @override
  void initState() {
    super.initState();
    mascotLines.addListener(_onLine);
    _delegate.addListener(_onRoute);
    mascotRouteObserver.popups.addListener(_onRoute);
  }

  void _onRoute() {
    if (!mounted) return;
    if (!_visible || mascotRouteObserver.popups.value > 0) _dismiss();
    setState(() {});
  }

  void _onLine() {
    final line = mascotLines.value;
    if (line == null || !mounted || !_visible) return;
    setState(() {
      _text = line.text;
      _showing = true;
    });
    _pop.forward(from: 0);
    _hide?.cancel();
    final ms = (1600 + line.text.length * 55).clamp(2400, 5500);
    _hide = Timer(Duration(milliseconds: ms), _dismiss);
  }

  Future<void> _dismiss() async {
    _hide?.cancel();
    if (!mounted || !_showing) return;
    await _pop.reverse();
    if (mounted) setState(() => _showing = false);
  }

  HelpTopic get _topic {
    if (_path == '/') return HelpTopic.home;
    return mascotBoardEditing ? HelpTopic.boardEditing : HelpTopic.board;
  }

  void _openHelp() {
    final context = _delegate.navigatorKey.currentContext;
    if (context == null) return;
    _dismiss();
    celebrateMascot();
    showHelpSheet(context, _topic);
  }

  @override
  void dispose() {
    mascotLines.removeListener(_onLine);
    _delegate.removeListener(_onRoute);
    mascotRouteObserver.popups.removeListener(_onRoute);
    _hide?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible && mascotRouteObserver.popups.value == 0;
    final speaking = ref.watch(speechProvider).speaking;
    final status = Env.hasBackend ? ref.watch(syncStatusProvider).value : null;
    final syncing = status != null && (status.uploading || status.downloading);
    final top = MediaQuery.paddingOf(context).top;
    // Quadro posicionado para o balão ficar centrado na barra e começar a
    // 12 px da borda, como os ícones do outro lado.
    final frameTop = top + appBarHeight / 2 - _size * _bubbleCenterY;
    final frameLeft = 12 - _size * _bubbleLeft;

    return Stack(
      children: [
        Positioned(
          left: frameLeft,
          top: frameTop,
          child: IgnorePointer(
            ignoring: !visible,
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: Semantics(
                button: true,
                label: 'Ajuda sobre esta tela',
                child: Material(
                  type: MaterialType.transparency,
                  child: InkResponse(
                    radius: _size * 0.45,
                    onTap: _openHelp,
                    child: ValueListenableBuilder<String?>(
                      valueListenable: speaking,
                      builder: (context, key, _) => AnimatedBuilder(
                        animation: _pop,
                        builder: (context, _) => Mascot(
                          size: _size,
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
        ),
        if (_showing && visible)
          Positioned(
            left: 12,
            top: frameTop + _size * _bubbleBottom + 2,
            child: _SpeechBubble(
              text: _text,
              animation: _pop,
              onTap: _dismiss,
            ),
          ),
      ],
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
