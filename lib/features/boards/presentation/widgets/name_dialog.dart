import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/app_icon.dart';

/// Pede um nome curto. Devolve `null` se a pessoa fechar sem salvar.
Future<String?> showNameDialog(BuildContext context, {String initial = ''}) {
  final controller = TextEditingController(text: initial);
  void submit(BuildContext ctx) {
    final value = controller.text.trim();
    if (value.isNotEmpty) Navigator.of(ctx).pop(value);
  }

  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Nome'),
        onSubmitted: (_) => submit(ctx),
      ),
      actions: [
        IconButton(
          tooltip: 'Cancelar',
          onPressed: () => Navigator.of(ctx).pop(),
          icon: const AppIcon(AppIcons.close),
        ),
        IconButton.filled(
          tooltip: 'Salvar',
          onPressed: () => submit(ctx),
          icon: const AppIcon(AppIcons.check),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}
