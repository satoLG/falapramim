import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../web/auth_url.dart';

/// Tela mostrada quando o app não conseguiu abrir, no lugar de uma tela
/// vazia. Mostra o erro (ajuda a descobrir o problema) e deixa tentar de
/// novo.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fala pra mim',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // O fundo das telas do app é transparente (rabiscos por baixo); aqui
      // não há rabiscos, então pinta o fundo do tema para o texto aparecer.
      home: Builder(
        builder: (context) => Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Não deu para abrir o app.',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    '$error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$error'.contains('banco local')
                        ? 'Provavelmente o app está aberto em outra aba e '
                              'ela segura os dados. Feche as outras abas com '
                              'o app e toque em Tentar de novo.'
                        : 'Se continuar, feche esta aba (e outras com o '
                              'app) e abra o app de novo.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: reloadWithoutAuthParams,
                    child: const Text('Tentar de novo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
