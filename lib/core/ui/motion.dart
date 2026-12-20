import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_icon.dart';

/// Animações de feedback: mostram que algo está acontecendo (carregando,
/// sincronizando, falando). Com "reduzir movimento" ligado no aparelho,
/// ficam paradas no estado final.

/// Base das animações em laço: um controller que repete enquanto o widget
/// está na tela e para quando o aparelho pede menos movimento.
abstract class _LoopState<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin {
  Duration get period;

  late final AnimationController loop = AnimationController(
    vsync: this,
    duration: period,
  );

  bool get still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (still) {
      loop.stop();
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}

/// Lugar de uma imagem que ainda não chegou: um brilho atravessa a área e
/// o ícone de imagem pulsa no meio. Nunca fica um buraco vazio.
class ImagePlaceholder extends StatefulWidget {
  const ImagePlaceholder({super.key, this.borderRadius = 14, this.iconSize});

  final double borderRadius;
  final double? iconSize;

  @override
  State<ImagePlaceholder> createState() => _ImagePlaceholderState();
}

class _ImagePlaceholderState extends _LoopState<ImagePlaceholder> {
  @override
  Duration get period => const Duration(milliseconds: 1400);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.onSurface.withValues(alpha: 0.06);
    final shine = scheme.onSurface.withValues(alpha: 0.14);
    return Semantics(
      label: 'Carregando imagem',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: AnimatedBuilder(
          animation: loop,
          builder: (context, child) {
            final t = still ? 0.5 : loop.value;
            // O brilho vai de fora à esquerda até fora à direita.
            final x = -1.5 + t * 3;
            final pulse = 0.45 + 0.35 * math.sin(t * math.pi);
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(x - 1, -0.3),
                  end: Alignment(x + 1, 0.3),
                  colors: [base, shine, base],
                  stops: const [0.25, 0.5, 0.75],
                ),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final side =
                      widget.iconSize ??
                      (box.biggest.shortestSide * 0.28).clamp(16.0, 40.0);
                  return Center(
                    child: Opacity(
                      opacity: pulse,
                      child: AppIcon(
                        AppIcons.image,
                        size: side,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Bloco cinza com brilho, no lugar de um conteúdo que ainda está vindo
/// (lista de pranchas, cards).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.borderRadius = 20});

  final double borderRadius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends _LoopState<SkeletonBox> {
  @override
  Duration get period => const Duration(milliseconds: 1400);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.onSurface.withValues(alpha: 0.06);
    final shine = scheme.onSurface.withValues(alpha: 0.12);
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final x = -1.5 + (still ? 0.5 : loop.value) * 3;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(x - 1, -0.3),
              end: Alignment(x + 1, 0.3),
              colors: [base, shine, base],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}

/// Barras de som subindo e descendo: algo está tocando ou falando.
class SoundWaves extends StatefulWidget {
  const SoundWaves({super.key, this.size = 20, this.color, this.bars = 4});

  final double size;
  final Color? color;
  final int bars;

  @override
  State<SoundWaves> createState() => _SoundWavesState();
}

class _SoundWavesState extends _LoopState<SoundWaves> {
  @override
  Duration get period => const Duration(milliseconds: 900);

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ?? IconTheme.of(context).color ?? Colors.black;
    final size = widget.size;
    final gap = size * 0.12;
    final width = (size - gap * (widget.bars - 1)) / widget.bars;
    return Semantics(
      label: 'Tocando',
      child: SizedBox.square(
        dimension: size,
        child: AnimatedBuilder(
          animation: loop,
          builder: (context, _) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.bars; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Container(
                  width: width,
                  height: size * _height(i),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(width),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  double _height(int i) {
    if (still) return const [0.5, 0.9, 0.7, 0.4][i % 4];
    final phase = loop.value * 2 * math.pi + i * 1.3;
    return 0.3 + 0.7 * (0.5 + 0.5 * math.sin(phase));
  }
}

/// Gira o filho sem parar (ex.: ícone de sincronizar).
class Spinning extends StatefulWidget {
  const Spinning({super.key, required this.child});

  final Widget child;

  @override
  State<Spinning> createState() => _SpinningState();
}

class _SpinningState extends _LoopState<Spinning> {
  @override
  Duration get period => const Duration(milliseconds: 1100);

  @override
  Widget build(BuildContext context) {
    if (still) return widget.child;
    return RotationTransition(turns: loop, child: widget.child);
  }
}

/// Faz o filho pulsar (opacidade e um pouco de escala): esperando algo,
/// como conectar à nuvem.
class Pulsing extends StatefulWidget {
  const Pulsing({super.key, required this.child});

  final Widget child;

  @override
  State<Pulsing> createState() => _PulsingState();
}

class _PulsingState extends _LoopState<Pulsing> {
  @override
  Duration get period => const Duration(milliseconds: 1300);

  @override
  Widget build(BuildContext context) {
    if (still) return widget.child;
    return AnimatedBuilder(
      animation: loop,
      builder: (context, child) {
        final wave = 0.5 + 0.5 * math.sin(loop.value * 2 * math.pi);
        return Opacity(
          opacity: 0.45 + 0.55 * wave,
          child: Transform.scale(scale: 0.92 + 0.08 * wave, child: child),
        );
      },
      child: widget.child,
    );
  }
}
