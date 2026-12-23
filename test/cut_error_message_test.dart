import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/features/boards/presentation/widgets/card_editor_sheet.dart';

void main() {
  test('falta de memória no recorte tem mensagem própria', () {
    expect(
      cutErrorMessage(Exception('memoria: RangeError: Out of memory')),
      contains('Faltou memória'),
    );
  });

  test('outros erros do recorte pedem para tentar de novo', () {
    expect(
      cutErrorMessage(Exception('modelo: falhou')),
      'Não deu para tirar o fundo agora. Tente de novo.',
    );
  });
}
