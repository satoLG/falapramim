import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'background_remover_stub.dart'
    if (dart.library.js_interop) 'background_remover_web.dart'
    as impl;

/// Tira o fundo de uma imagem e a deixa com cara de desenho, no próprio
/// aparelho, sem custo.
///
/// Os arquivos do recorte (~57 MB) baixam em segundo plano depois que a
/// pessoa entra no app ([prepare]). Enquanto não estão no aparelho (sem
/// internet, navegador sem suporte, fora do web), [available] fica falso e
/// a opção nem aparece.
final class BackgroundRemover {
  BackgroundRemover._();

  static final instance = BackgroundRemover._();

  final ValueNotifier<bool> available = ValueNotifier(false);

  Future<void>? _preparing;
  bool _scheduled = false;

  /// Começa o download daqui a pouco, sem disputar a rede com a abertura.
  void prepareSoon() {
    if (_scheduled || !kIsWeb) return;
    _scheduled = true;
    Future<void>.delayed(const Duration(seconds: 4), prepare);
  }

  /// Baixa o que faltar, uma vez por abertura do app.
  Future<void> prepare() => _preparing ??= () async {
    try {
      available.value = await impl.prepareCutout();
    } catch (_) {
      available.value = false;
    }
  }();

  /// PNG só com o objeto principal, fundo transparente e cortado em volta
  /// dele; nulo se não achou nada.
  Future<Uint8List?> remove(Uint8List image) => impl.cutout(image);

  /// Filtro "desenho" (cores chapadas e contorno; borda de adesivo se a
  /// imagem não tem fundo). Não precisa de download: só do navegador.
  bool get canDraw => impl.canDraw();

  Future<({Uint8List bytes, String type})?> toDrawing(Uint8List image) =>
      impl.drawing(image);
}
