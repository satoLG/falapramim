import 'package:material_ui/material_ui.dart';

import 'mascot.dart';

/// Prévia do balãozinho em todos os estados (`/mascote`), aberta mesmo sem
/// entrar na conta.
class MascotPreviewPage extends StatefulWidget {
  const MascotPreviewPage({super.key});

  @override
  State<MascotPreviewPage> createState() => _MascotPreviewPageState();
}

class _MascotPreviewPageState extends State<MascotPreviewPage> {
  bool _talking = false;
  bool _syncing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Balãozinho')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Mascot(size: 220, talking: _talking, syncing: _syncing),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilterChip(
                  label: const Text('Falando'),
                  selected: _talking,
                  onSelected: (v) => setState(() => _talking = v),
                ),
                FilterChip(
                  label: const Text('Sincronizando'),
                  selected: _syncing,
                  onSelected: (v) => setState(() => _syncing = v),
                ),
                ActionChip(
                  label: const Text('Comemorar'),
                  onPressed: celebrateMascot,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
