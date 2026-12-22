import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Recebe o progresso da permanência (0 a 1) e o toque a usar no lugar do
/// toque direto, para o alvo saber quando um toque é só o eco da própria
/// permanência.
typedef DwellWidgetBuilder = Widget Function(
  BuildContext context,
  Animation<double> progress,
  VoidCallback onTap,
);

/// Seleção por permanência: o ponteiro parado em cima por [duration]
/// chama [onActivate], com um anel enchendo enquanto isso.
///
/// Só ponteiros que passam por cima sem tocar (mouse, rastreador ocular no
/// iPad, Controle Ocular do Windows) contam; o toque na tela não. Depois de
/// ativar, o alvo só ativa de novo quando o ponteiro sai e volta: o olhar
/// parado não repete a palavra. Se a Permanência do próprio sistema também
/// estiver ligada, o toque que ela gera logo depois é ignorado, para a
/// palavra não sair duas vezes.
class DwellTarget extends StatefulWidget {
  const DwellTarget({
    super.key,
    required this.enabled,
    required this.duration,
    required this.onActivate,
    required this.builder,
  });

  final bool enabled;
  final Duration duration;
  final VoidCallback onActivate;
  final DwellWidgetBuilder builder;

  @override
  State<DwellTarget> createState() => _DwellTargetState();
}

class _DwellTargetState extends State<DwellTarget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..addStatusListener(_onStatus);

  /// O ponteiro está em cima do alvo.
  bool _inside = false;

  /// Pode ativar por permanência (volta a poder quando o ponteiro sai).
  bool _armed = true;

  /// A última ativação, com o ponteiro ainda em cima, foi por permanência.
  bool _firedByDwell = false;

  @override
  void didUpdateWidget(DwellTarget old) {
    super.didUpdateWidget(old);
    if (old.duration != widget.duration) _progress.duration = widget.duration;
    if (!widget.enabled) _progress.reset();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  static bool _hovers(PointerEvent e) => e.kind != PointerDeviceKind.touch;

  void _enter(PointerEvent e) {
    if (!_hovers(e) || _inside) return;
    _inside = true;
    if (widget.enabled && _armed) _progress.forward(from: 0);
  }

  void _exit(PointerEvent e) {
    if (!mounted) return;
    _inside = false;
    _armed = true;
    _firedByDwell = false;
    _progress.reset();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _armed = false;
    _firedByDwell = true;
    _progress.reset();
    widget.onActivate();
  }

  void _tap() {
    if (!mounted) return;
    if (_inside && _firedByDwell) return;
    _progress.reset();
    if (_inside) _armed = false;
    widget.onActivate();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: _enter,
      onHover: _enter,
      onExit: _exit,
      child: widget.builder(context, _progress, _tap),
    );
  }
}

/// Anel que enche conforme [progress]; some quando está vazio.
class DwellRing extends StatelessWidget {
  const DwellRing({
    super.key,
    required this.progress,
    required this.color,
    this.strokeWidth = 8,
    this.backdrop,
  });

  final Animation<double> progress;
  final Color color;
  final double strokeWidth;

  /// Disco atrás do anel, para ele aparecer sobre qualquer imagem.
  final Color? backdrop;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress,
          color: color,
          strokeWidth: strokeWidth,
          backdrop: backdrop,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
    required this.backdrop,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double strokeWidth;
  final Color? backdrop;

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value;
    if (value <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - strokeWidth / 2;
    if (radius <= 0) return;
    if (backdrop case final fill?) {
      canvas.drawCircle(
        center,
        radius + strokeWidth / 2,
        Paint()..color = fill,
      );
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = color.withValues(alpha: 0.25),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.backdrop != backdrop;
}

/// Botão que só age segurando por [holdTime], com o anel enchendo em volta
/// do ícone. Um toque curto (o que a Permanência do sistema faz) não faz
/// nada. Leitores de tela ativam com o toque longo deles.
class HoldToPress extends StatefulWidget {
  const HoldToPress({
    super.key,
    required this.label,
    required this.holdTime,
    required this.onPressed,
    required this.child,
    this.size = 48,
  });

  final String label;
  final Duration holdTime;
  final VoidCallback onPressed;
  final Widget child;
  final double size;

  @override
  State<HoldToPress> createState() => _HoldToPressState();
}

class _HoldToPressState extends State<HoldToPress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.holdTime,
  )..addStatusListener(_onStatus);

  @override
  void didUpdateWidget(HoldToPress old) {
    super.didUpdateWidget(old);
    if (old.holdTime != widget.holdTime) _progress.duration = widget.holdTime;
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _progress.reset();
    widget.onPressed();
  }

  // O botão pode sumir enquanto o dedo ainda está em cima (o toque abriu
  // outra tela); o soltar chega depois.
  void _release() {
    if (mounted) _progress.reset();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: widget.label,
      onLongPress: widget.onPressed,
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _progress.forward(from: 0),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: SizedBox.square(
          dimension: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: DwellRing(
                    progress: _progress,
                    color: scheme.primary,
                    strokeWidth: 3,
                  ),
                ),
              ),
              widget.child,
            ],
          ),
        ),
      ),
    );
  }
}
