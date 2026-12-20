import 'package:logging/logging.dart';

final _log = Logger('boot');

/// Passo da abertura do app em andamento. Se a abertura travar, a tela de
/// erro mostra este passo, o que ajuda a achar o problema em aparelhos onde
/// não dá para ver o console (ex.: Safari do iPhone).
String bootStage = 'início';

void enterBootStage(String stage) {
  bootStage = stage;
  _log.info('Abrindo: $stage');
}
