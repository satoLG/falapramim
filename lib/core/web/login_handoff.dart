import 'login_handoff_stub.dart'
    if (dart.library.js_interop) 'login_handoff_web.dart'
    as impl;

/// Recebe o login feito em outra tela do mesmo app (web).
///
/// No app instalado no iPhone, o login do Google abre numa tela do Safari
/// por cima do app, e o app continua aberto embaixo. A página que volta do
/// Google (`web/index.html`) não abre outro app, que travaria esperando o
/// banco local: ela pergunta se há um app aberto e entrega o código de login
/// para ele trocar por uma sessão ([exchange]).
///
/// Se outra tela do app entrar por conta própria, a sessão nova aparece no
/// armazenamento do navegador, e esta tela a adota ([recover]) enquanto
/// ninguém estiver logado aqui ([signedIn]). Fora do web, não faz nada.
void listenForLoginHandoff({
  required Future<void> Function(String code) exchange,
  required Future<void> Function(String session) recover,
  required bool Function() signedIn,
}) => impl.listen(exchange: exchange, recover: recover, signedIn: signedIn);

/// Se o app roda instalado na tela de início (web), e não numa aba.
bool isInstalledWebApp() => impl.isInstalledWebApp();
