import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/core/web/auth_url.dart';

void main() {
  Uri? clean(String url) =>
      withoutAuthParams(Uri.parse(url), authUrlParameters);

  test('tira o código de login e mantém a rota', () {
    expect(
      clean('https://x.io/app/?code=abc#/prancha/1').toString(),
      'https://x.io/app/#/prancha/1',
    );
    expect(clean('https://x.io/app/?code=abc').toString(), 'https://x.io/app/');
  });

  test('mantém outros parâmetros e tira erro no fragmento', () {
    expect(
      clean('https://x.io/app/?v=2&error=x').toString(),
      'https://x.io/app/?v=2',
    );
    expect(
      clean('https://x.io/app/#error=access_denied&error_code=403').toString(),
      'https://x.io/app/',
    );
  });

  test('endereço sem login fica como está', () {
    expect(clean('https://x.io/app/#/entrar'), isNull);
    expect(clean('https://x.io/app/?v=2'), isNull);
  });

  test('lê o código de login do endereço', () {
    expect(loginCodeFrom(Uri.parse('https://x.io/app/?code=abc')), 'abc');
    expect(loginCodeFrom(Uri.parse('https://x.io/app/?code=')), isNull);
    expect(loginCodeFrom(Uri.parse('https://x.io/app/#/entrar')), isNull);
  });
}
