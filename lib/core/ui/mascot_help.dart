import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/env.dart';
import '../providers.dart';
import 'app_icon.dart';
import 'mascot.dart';

/// Telas que o balãozinho sabe explicar.
enum HelpTopic { home, board, boardEditing }

/// O balãozinho fixo no canto de cima, à esquerda, em todas as telas. Fala
/// junto com os cards, olha para cima quando sincroniza e, ao ser tocado,
/// explica a tela em que a pessoa está.
class MascotHelpButton extends ConsumerWidget {
  const MascotHelpButton({super.key, required this.topic, this.size = 44});

  final HelpTopic topic;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speaking = ref.watch(speechProvider).speaking;
    final status = Env.hasBackend ? ref.watch(syncStatusProvider).value : null;
    final syncing = status != null && (status.uploading || status.downloading);
    return Tooltip(
      message: 'Ajuda',
      child: Semantics(
        button: true,
        label: 'Ajuda sobre esta tela',
        child: InkResponse(
          radius: size * 0.7,
          onTap: () {
            celebrateMascot();
            showHelpSheet(context, topic);
          },
          child: ValueListenableBuilder<String?>(
            valueListenable: speaking,
            builder: (context, key, _) =>
                Mascot(size: size, talking: key != null, syncing: syncing),
          ),
        ),
      ),
    );
  }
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
              Row(
                children: [
                  const Mascot(size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_intro[topic]!, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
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
