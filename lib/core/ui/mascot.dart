import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

/// Quantas vezes o balãozinho deve comemorar (card ou prancha criados).
/// Cada aumento faz os balãozinhos na tela darem um pulinho.
final mascotCelebrations = ValueNotifier<int>(0);

void celebrateMascot() => mascotCelebrations.value++;

/// O balãozinho do app (`assets/rive/balao.riv`, feito em
/// `tool/mascote/build.py`). Parado, ele respira e pisca; [talking] mexe a
/// boca e solta notinhas; [syncing] olha para cima com reticências.
class Mascot extends StatefulWidget {
  const Mascot({
    super.key,
    this.size = 48,
    this.talking = false,
    this.syncing = false,
  });

  final double size;
  final bool talking;
  final bool syncing;

  /// Nos testes do Flutter o motor do Rive não existe; o balão vira só um
  /// espaço vazio do mesmo tamanho.
  static bool get available =>
      kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> {
  FileLoader? _loader;
  BooleanInput? _talking;
  BooleanInput? _syncing;
  TriggerInput? _celebrate;

  @override
  void initState() {
    super.initState();
    if (Mascot.available) {
      _loader = FileLoader.fromAsset(
        'assets/rive/balao.riv',
        riveFactory: Factory.rive,
      );
    }
    mascotCelebrations.addListener(_onCelebrate);
  }

  void _onLoaded(RiveLoaded state) {
    final machine = state.controller.stateMachine;
    // ignore: deprecated_member_use
    _talking = machine.boolean('falando');
    // ignore: deprecated_member_use
    _syncing = machine.boolean('sincronizando');
    // ignore: deprecated_member_use
    _celebrate = machine.trigger('comemorar');
    _apply();
  }

  void _apply() {
    _talking?.value = widget.talking;
    _syncing?.value = widget.syncing;
  }

  void _onCelebrate() => _celebrate?.fire();

  @override
  void didUpdateWidget(Mascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _apply();
  }

  @override
  void dispose() {
    mascotCelebrations.removeListener(_onCelebrate);
    _talking?.dispose();
    _syncing?.dispose();
    _celebrate?.dispose();
    _loader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loader = _loader;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: loader == null
            ? null
            : RiveWidgetBuilder(
                fileLoader: loader,
                stateMachineSelector: const StateMachineNamed('Balao'),
                onLoaded: _onLoaded,
                builder: (context, state) => switch (state) {
                  RiveLoaded() => RiveWidget(
                    controller: state.controller,
                    fit: Fit.contain,
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
      ),
    );
  }
}
