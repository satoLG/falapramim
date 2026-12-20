import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

import 'mascot.dart';

/// Ícone do app (mão + linha + balãozinho). Mostra o PNG na hora e, por
/// cima, o mesmo ícone em Rive (`assets/rive/icone.riv`), em que o
/// balãozinho pisca e a notinha balança. O primeiro quadro do Rive é igual
/// ao PNG, então a troca não aparece.
class AppLogo extends StatefulWidget {
  const AppLogo({super.key, this.size = 120});

  final double size;

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> {
  FileLoader? _loader;

  @override
  void initState() {
    super.initState();
    if (Mascot.available) {
      _loader = FileLoader.fromAsset(
        'assets/rive/icone.riv',
        riveFactory: Factory.rive,
      );
    }
  }

  @override
  void dispose() {
    _loader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loader = _loader;
    return Semantics(
      image: true,
      label: 'Fala pra mim',
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/brand/icon.png'),
            if (loader != null)
              RiveWidgetBuilder(
                fileLoader: loader,
                stateMachineSelector: const StateMachineNamed('Icone'),
                builder: (context, state) => switch (state) {
                  RiveLoaded() => RiveWidget(
                    controller: state.controller,
                    fit: Fit.contain,
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
          ],
        ),
      ),
    );
  }
}
