import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Fundo do app todo: a cor do tema (papel no claro) com rabiscos
/// desenhados à mão espalhados bem de leve, como o papel de parede de uma
/// conversa. O ladrilho (`assets/brand/fundo.svg`, gerado por
/// `tool/fundo/build_fundo.py`) vira imagem uma vez e se repete; a cor do
/// traço muda com o tema.
class DoodleBackground extends StatefulWidget {
  const DoodleBackground({super.key, required this.child});

  final Widget child;

  static const _asset = 'assets/brand/fundo.svg';
  static const tile = 420.0;

  @override
  State<DoodleBackground> createState() => _DoodleBackgroundState();
}

class _DoodleBackgroundState extends State<DoodleBackground> {
  ui.Image? _tile;
  double _scale = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Até 2x basta para um traço tão leve e economiza memória.
    final scale = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    if (scale != _scale) {
      _scale = scale;
      _load(scale);
    }
  }

  Future<void> _load(double scale) async {
    try {
      final info = await vg.loadPicture(
        const SvgAssetLoader(DoodleBackground._asset),
        null,
      );
      final side = (DoodleBackground.tile * scale).round();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..scale(side / info.size.width)
        ..drawPicture(info.picture);
      final image = await recorder.endRecording().toImage(side, side);
      info.picture.dispose();
      if (!mounted || scale != _scale) {
        image.dispose();
        return;
      }
      setState(() {
        _tile?.dispose();
        _tile = image;
      });
    } catch (_) {
      // Sem os rabiscos o app segue com o fundo liso.
    }
  }

  @override
  void dispose() {
    _tile?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final ink = dark
        ? Colors.white.withValues(alpha: 0.055)
        : const Color(0xFF3A3226).withValues(alpha: 0.075);
    return CustomPaint(
      painter: _DoodlePainter(
        paper: scheme.surface,
        ink: ink,
        tile: _tile,
        scale: _scale,
      ),
      child: widget.child,
    );
  }
}

class _DoodlePainter extends CustomPainter {
  _DoodlePainter({
    required this.paper,
    required this.ink,
    required this.tile,
    required this.scale,
  });

  final Color paper;
  final Color ink;
  final ui.Image? tile;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = paper);
    final image = tile;
    if (image == null || scale == 0) return;
    final m = Matrix4.diagonal3Values(1 / scale, 1 / scale, 1).storage;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ImageShader(
          image,
          TileMode.repeated,
          TileMode.repeated,
          m,
          filterQuality: kIsWeb ? FilterQuality.low : FilterQuality.medium,
        )
        ..colorFilter = ColorFilter.mode(ink, BlendMode.srcIn),
    );
  }

  @override
  bool shouldRepaint(_DoodlePainter old) =>
      old.paper != paper || old.ink != ink || old.tile != tile;
}
