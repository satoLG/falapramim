import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/ui/app_icon.dart';
import '../../core/ui/motion.dart';
import 'tts_engine.dart';
import 'voice_settings_controller.dart';

/// Frase usada para ouvir uma voz: palavras com "ão" e "zz" mostram rápido
/// se a voz é mesmo do português do Brasil.
const _sample = 'Eu quero pão e pizza.';

Future<void> showVoiceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _VoiceSheet(),
  );
}

class _VoiceSheet extends ConsumerStatefulWidget {
  const _VoiceSheet();

  @override
  ConsumerState<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<_VoiceSheet> {
  late final Future<List<TtsVoice>> _voices = ref.read(speechProvider).voices();
  bool _showAll = false;
  bool _sampleFailed = false;

  /// Voz neural cuja amostra está baixando ou tocando.
  String? _playing;

  @override
  void initState() {
    super.initState();
    // Busca as amostras já, para tocarem logo no toque (o iPhone só deixa
    // tocar som pouco depois do toque).
    final neural = ref.read(neuralVoiceProvider);
    if (neural != null && ref.read(voiceSettingsProvider).neural) {
      for (final voice in neuralVoices.keys) {
        unawaited(neural.sample(voice, _sample));
      }
    }
  }

  Future<void> _chooseNeural(String voice) async {
    final neural = ref.read(neuralVoiceProvider);
    if (neural == null) return;
    final changed = ref.read(voiceSettingsProvider).neuralVoice != voice;
    await ref.read(voiceSettingsProvider.notifier).setNeuralVoice(voice);
    setState(() => _playing = voice);
    final ok = await neural.preview(voice, _sample);
    if (mounted) {
      setState(() {
        _sampleFailed = !ok;
        if (_playing == voice) _playing = null;
      });
    }
    if (changed) unawaited(neural.backfill(allVoices: true));
  }

  Future<void> _choose(TtsVoice? voice) async {
    await ref.read(voiceSettingsProvider.notifier).setVoice(voice);
    await ref.read(speechProvider).say(_sample);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final settings = ref.watch(voiceSettingsProvider);
    final active = ref.read(speechProvider).activeVoice;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Voz',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('Velocidade'),
                Expanded(
                  child: Slider(
                    value: settings.speed,
                    min: VoiceSettings.minSpeed,
                    max: VoiceSettings.maxSpeed,
                    divisions: 10,
                    label: '${settings.speed.toStringAsFixed(1)}x',
                    onChanged: (v) =>
                        ref.read(voiceSettingsProvider.notifier).setSpeed(v),
                    onChangeEnd: (_) => ref.read(speechProvider).say(_sample),
                  ),
                ),
              ],
            ),
            if (ref.read(neuralVoiceProvider) != null) ...[
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Voz neural nos cards'),
                subtitle: const Text(
                  'Gerada na internet ao salvar o card; depois toca sem '
                  'internet. Até lá, usa a voz do aparelho.',
                ),
                value: settings.neural,
                onChanged: (on) async {
                  await ref.read(voiceSettingsProvider.notifier).setNeural(on);
                  if (on) unawaited(ref.read(neuralVoiceProvider)?.backfill());
                },
              ),
              if (settings.neural) ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in neuralVoices.entries)
                      ChoiceChip(
                        avatar: _playing == entry.key
                            ? const SoundWaves(size: 16)
                            : null,
                        label: Text(entry.value),
                        selected: settings.neuralVoice == entry.key,
                        onSelected: (_) => _chooseNeural(entry.key),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Text(
                    _sampleFailed
                        ? 'Não deu para tocar a amostra. Confira a internet.'
                        : 'Toque numa voz para ouvir. Os cards com voz '
                              'gravada continuam com a gravação.',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ),
                // Folga antes da fala neural: menos = som mais imediato;
                // se o começo da palavra sumir, aumente.
                Row(
                  children: [
                    const Text('Espera antes da fala'),
                    Expanded(
                      child: Slider(
                        value: settings.leadInMs.toDouble(),
                        max: VoiceSettings.maxLeadInMs.toDouble(),
                        divisions: VoiceSettings.maxLeadInMs ~/ 25,
                        label: '${settings.leadInMs} ms',
                        onChanged: (v) => ref
                            .read(voiceSettingsProvider.notifier)
                            .setLeadIn(v.round()),
                        onChangeEnd: (_) => ref
                            .read(neuralVoiceProvider)
                            ?.preview(settings.neuralVoice, _sample),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Menos espera, som mais rápido. Se o começo da palavra '
                    'sumir, aumente um pouco.',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
            const Divider(),
            Flexible(
              child: FutureBuilder<List<TtsVoice>>(
                future: _voices,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final all = snapshot.data!;
                  final portuguese = all.where((v) => v.isPortuguese).toList()
                    ..sort((a, b) {
                      if (a.isBrazilian != b.isBrazilian) {
                        return a.isBrazilian ? -1 : 1;
                      }
                      return a.name.compareTo(b.name);
                    });
                  final list = _showAll || portuguese.isEmpty ? all : portuguese;
                  if (all.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Este aparelho não informou as vozes. O app usa a voz '
                        'padrão em português.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    );
                  }
                  return ListView(
                    shrinkWrap: true,
                    children: [
                      _VoiceTile(
                        title: 'Automática',
                        subtitle: active == null
                            ? 'A melhor voz em português do Brasil'
                            : 'Agora: ${active.name}',
                        selected: settings.voiceName == null,
                        onTap: () => _choose(null),
                      ),
                      for (final v in list)
                        _VoiceTile(
                          title: v.name,
                          subtitle: v.tag,
                          selected: settings.voiceName == v.id,
                          onTap: () => _choose(v),
                        ),
                      if (portuguese.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => _showAll = !_showAll),
                          child: Text(
                            _showAll
                                ? 'Só vozes em português'
                                : 'Ver vozes de outros idiomas',
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Text(
                          'Vozes melhores podem ser baixadas nos ajustes do '
                          'aparelho. No iPhone: Ajustes > Acessibilidade > '
                          'Conteúdo Falado > Vozes > Português (Brasil).',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceTile extends StatelessWidget {
  const _VoiceTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      title: Text(title),
      subtitle: Text(subtitle),
      selected: selected,
      selectedColor: scheme.onSurface,
      leading: SizedBox(
        width: 24,
        child: selected ? const AppIcon(AppIcons.check) : null,
      ),
      trailing: const AppIcon(AppIcons.play, size: 20),
      onTap: onTap,
    );
  }
}
