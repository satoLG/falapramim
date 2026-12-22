import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/app_icon.dart';
import 'dwell.dart';
import 'gaze_settings.dart';

/// Botão da barra que respeita a trava do olhar: destravado é um botão
/// comum; travado, só age segurando ([GazeSettings.holdTime]).
class GuardedIconButton extends ConsumerWidget {
  const GuardedIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final AppIcons icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(gazeSettingsProvider.select((s) => s.lock));
    if (!locked) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: AppIcon(icon),
      );
    }
    // Do tamanho dos outros botões de ícone (maior no rastreio ocular).
    final side = Theme.of(context).iconButtonTheme.style?.minimumSize
        ?.resolve(const {})
        ?.height;
    return HoldToPress(
      label: tooltip,
      holdTime: GazeSettings.holdTime,
      onPressed: onPressed,
      size: side ?? 48,
      child: AppIcon(icon),
    );
  }
}

/// Botões da barra: no rastreio ocular, com espaço entre eles.
List<Widget> gazeSpaced(bool tracking, List<Widget> actions) => [
  for (var i = 0; i < actions.length; i++) ...[
    if (tracking && i > 0) const SizedBox(width: 12),
    actions[i],
  ],
];

/// Abre os ajustes do olhar.
class GazeButton extends StatelessWidget {
  const GazeButton({super.key});

  @override
  Widget build(BuildContext context) => GuardedIconButton(
    icon: AppIcons.eye,
    tooltip: 'Rastreio ocular',
    onPressed: () => showGazeSheet(context),
  );
}

Future<void> showGazeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const GazeSheet(),
  );
}

/// Ajustes do olhar: permanência e tempo, espaço entre os cards e trava.
/// Cada mudança vale na hora.
class GazeSheet extends ConsumerWidget {
  const GazeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(gazeSettingsProvider);
    final gaze = ref.read(gazeSettingsProvider.notifier);
    final seconds = (settings.dwellMs / 1000)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceFirst('.', ',');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              title: const Text('Rastreio ocular'),
              value: settings.tracking,
              onChanged: gaze.setTracking,
            ),
            if (settings.tracking)
              _Stepper(
                label: 'Tempo',
                value: '$seconds s',
                onMinus: settings.dwellMs > GazeSettings.minDwellMs
                    ? () => gaze.setDwellMs(
                        settings.dwellMs - GazeSettings.dwellStepMs,
                      )
                    : null,
                onPlus: settings.dwellMs < GazeSettings.maxDwellMs
                    ? () => gaze.setDwellMs(
                        settings.dwellMs + GazeSettings.dwellStepMs,
                      )
                    : null,
              ),
            _Stepper(
              label: 'Espaço entre cards',
              value: '${settings.spacing}',
              onMinus: settings.spacing > GazeSettings.minSpacing
                  ? () => gaze.setSpacing(settings.spacing - 1)
                  : null,
              onPlus: settings.spacing < GazeSettings.maxSpacing
                  ? () => gaze.setSpacing(settings.spacing + 1)
                  : null,
            ),
            SwitchListTile(
              title: const Text('Travar edição'),
              value: settings.lock,
              onChanged: gaze.setLock,
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.titleMedium)),
          IconButton.outlined(
            tooltip: 'Menos ${label.toLowerCase()}',
            onPressed: onMinus,
            icon: const AppIcon(AppIcons.minus, size: 20),
          ),
          SizedBox(
            width: 88,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
            ),
          ),
          IconButton.outlined(
            tooltip: 'Mais ${label.toLowerCase()}',
            onPressed: onPlus,
            icon: const AppIcon(AppIcons.plus, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Com algum ajuste do olhar ligado, mantém a árvore de acessibilidade
/// sempre montada. O "Ajustar ao item" do Rastreamento Ocular e do
/// AssistiveTouch usa essa árvore para achar os cards; no navegador, sem
/// ela a tela inteira é um bloco só.
class GazeSemantics extends ConsumerStatefulWidget {
  const GazeSemantics({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GazeSemantics> createState() => _GazeSemanticsState();
}

class _GazeSemanticsState extends ConsumerState<GazeSemantics> {
  SemanticsHandle? _handle;

  void _sync(bool on) {
    if (on && _handle == null) {
      _handle = SemanticsBinding.instance.ensureSemantics();
    } else if (!on && _handle != null) {
      _handle!.dispose();
      _handle = null;
    }
  }

  @override
  void dispose() {
    _handle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(
      gazeSettingsProvider.select((s) => s.tracking || s.lock),
    );
    _sync(on);
    return widget.child;
  }
}
