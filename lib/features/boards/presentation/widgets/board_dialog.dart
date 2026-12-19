import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/app_icon.dart';
import '../../../../core/ui/board_symbol.dart';

/// Nome e símbolo escolhidos para uma prancha.
typedef BoardDetails = ({String name, String icon});

/// Pede nome e símbolo da prancha. Devolve `null` se a pessoa fechar sem
/// salvar. Símbolos de outras pranchas ([usedByOthers]) aparecem apagados,
/// mas continuam disponíveis.
Future<BoardDetails?> showBoardDialog(
  BuildContext context, {
  String initialName = '',
  String? initialIcon,
  Iterable<String?> usedByOthers = const [],
}) {
  return showDialog<BoardDetails>(
    context: context,
    builder: (_) => _BoardDialog(
      initialName: initialName,
      initialIcon: initialIcon ?? firstFreeSymbol(usedByOthers),
      used: usedByOthers.whereType<String>().toSet(),
    ),
  );
}

class _BoardDialog extends StatefulWidget {
  const _BoardDialog({
    required this.initialName,
    required this.initialIcon,
    required this.used,
  });

  final String initialName;
  final String initialIcon;
  final Set<String> used;

  @override
  State<_BoardDialog> createState() => _BoardDialogState();
}

class _BoardDialogState extends State<_BoardDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  late String _icon = widget.initialIcon;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _name.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop((name: value, icon: _icon));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.initialName.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nome'),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 20),
            Text(
              'Símbolo',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in boardSymbols.entries)
                      _SymbolChoice(
                        name: entry.key,
                        label: entry.value,
                        selected: entry.key == _icon,
                        used: widget.used.contains(entry.key),
                        onTap: () => setState(() => _icon = entry.key),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Cancelar',
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.close),
        ),
        FilledIconAction(
          icon: AppIcons.check,
          tooltip: 'Salvar',
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _SymbolChoice extends StatelessWidget {
  const _SymbolChoice({
    required this.name,
    required this.label,
    required this.selected,
    required this.used,
    required this.onTap,
  });

  final String name;
  final String label;
  final bool selected;
  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected
        ? scheme.onPrimary
        : used
        ? scheme.onSurface.withValues(alpha: 0.3)
        : scheme.onSurface;
    return Tooltip(
      message: used && !selected ? '$label (já usado)' : label,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: selected ? scheme.primary : null,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(child: BoardSymbol(name, size: 26, color: color)),
          ),
        ),
      ),
    );
  }
}
