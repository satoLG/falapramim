import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

/// Quantas vezes o balãozinho deve comemorar (card ou prancha criados).
/// Cada aumento faz os balãozinhos na tela darem um pulinho.
final mascotCelebrations = ValueNotifier<int>(0);

void celebrateMascot() => mascotCelebrations.value++;

File? _sharedFile;
Future<File?>? _loading;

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

  /// Carrega `balao.riv` uma vez só, para todos os balões. Chamado em
  /// `main` antes da primeira tela; depois disso cada balão nasce pronto.
  static Future<File?> preload() {
    if (!available) return Future.value(null);
    return _loading ??= File.asset(
      'assets/rive/balao.riv',
      riveFactory: Factory.rive,
    ).then((file) => _sharedFile = file).catchError((Object _) => null);
  }

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> {
  RiveWidgetController? _controller;
  BooleanInput? _talking;
  BooleanInput? _syncing;
  TriggerInput? _celebrate;

  @override
  void initState() {
    super.initState();
    mascotCelebrations.addListener(_onCelebrate);
    final file = _sharedFile;
    if (file != null) {
      _attach(file);
    } else if (Mascot.available) {
      Mascot.preload().then((file) {
        if (mounted && file != null) setState(() => _attach(file));
      });
    }
  }

  /// Cria o controle na hora a partir do arquivo já carregado: o balão
  /// aparece no primeiro quadro, sem piscar (inclusive durante o Hero que o
  /// mantém parado no canto entre uma tela e outra).
  void _attach(File file) {
    final controller = RiveWidgetController(
      file,
      stateMachineSelector: StateMachineSelector.byName('Balao'),
    );
    _controller = controller;
    final machine = controller.stateMachine;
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
    // O arquivo é compartilhado por todos os balões; só o controle é deste.
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: controller == null
            ? null
            : RiveWidget(controller: controller, fit: Fit.contain),
      ),
    );
  }
}
