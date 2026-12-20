import 'package:material_ui/material_ui.dart';

import 'google_web_button_stub.dart'
    if (dart.library.js_interop) 'google_web_button_web.dart'
    as impl;

/// Botão oficial "Fazer login com o Google" (web). O Google desenha o botão
/// e cuida do login; o resultado chega pelo repositório de login. Fora do
/// web, não mostra nada.
///
/// Sempre no tema claro: o Google escolhe a cor ao criar o botão, e trocar
/// depois obriga a recriar (ele pisca e perde a conta já reconhecida).
Widget googleWebButton() => impl.googleWebButton();
