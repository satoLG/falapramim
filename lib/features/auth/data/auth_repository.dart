import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';

/// Id de quem usa o app sem conta. As linhas criadas assim levam esse
/// dono até a pessoa entrar com Google; no envio ele vira o id da conta.
const localUserId = 'local';

/// Quem está usando o app. `userId` nulo significa ninguém logado.
abstract interface class AuthRepository {
  String? get userId;
  Stream<String?> get userChanges;
  bool get canSignOut;

  /// Usando sem conta: tudo fica só neste aparelho, sem sincronizar.
  bool get isGuest;

  /// Começa a usar sem conta. Entrar com Google depois leva junto o que
  /// foi feito aqui.
  Future<void> continueAsGuest();

  /// Web: prepara o botão oficial do Google (que o app mostra com
  /// `googleWebButton`) e tenta entrar sem toque se a pessoa já estiver
  /// logada no Google neste navegador. Fora do web, não faz nada.
  Future<void> prepareGoogleButton();

  /// Erros do login pelo botão do Google (web).
  Stream<Object> get signInErrors;

  /// Login nativo do Google (iOS e Android).
  Future<void> signInWithGoogle();
  Future<void> signOut();
}

/// Login com Google trocado por uma sessão do Supabase.
///
/// Nos dois casos o Google entrega um ID token e o Supabase o troca por uma
/// sessão (`signInWithIdToken`), sem sair do app:
/// - iOS e Android: login nativo (google_sign_in).
/// - Web: botão oficial do Google (Google Identity Services). O login abre
///   numa janela do próprio Google, ou nem abre, se a pessoa já estiver
///   logada no Google neste navegador.
final class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client, this._prefs) {
    // Entrou com Google: deixa de ser o modo sem conta. Os dados locais
    // continuam e sobem para a conta (ver SyncController).
    _client.auth.onAuthStateChange.listen((state) {
      if (state.session != null && _prefs.containsKey(_guestKey)) {
        unawaited(_prefs.remove(_guestKey));
      }
    }, onError: (Object _) {});
  }

  final SupabaseClient _client;
  final SharedPreferences _prefs;
  bool _googleReady = false;
  final _errors = StreamController<Object>.broadcast();
  final _guestChanges = StreamController<void>.broadcast();

  static const _scopes = ['email', 'profile'];
  static const _guestKey = 'sem_conta';

  String? get _accountId => _client.auth.currentUser?.id;

  @override
  String? get userId => _accountId ?? (isGuest ? localUserId : null);

  @override
  bool get isGuest => _accountId == null && (_prefs.getBool(_guestKey) ?? false);

  @override
  Future<void> continueAsGuest() async {
    await _prefs.setBool(_guestKey, true);
    _guestChanges.add(null);
  }

  /// Começa pelo usuário atual e segue as mudanças de sessão.
  ///
  /// O fluxo do Supabase repete o último evento para quem chega; se esse
  /// evento foi um erro (ex.: código de login vencido ao reabrir a aba),
  /// quem escuta nunca receberia o usuário logado. Por isso o usuário atual
  /// vem primeiro e erros de login são ignorados aqui.
  @override
  Stream<String?> get userChanges => _userChanges().distinct();

  Stream<String?> _userChanges() {
    StreamSubscription<Object?>? auth;
    StreamSubscription<void>? guest;
    late final StreamController<String?> out;
    out = StreamController<String?>(
      onListen: () {
        out.add(userId);
        auth = _client.auth.onAuthStateChange.listen(
          (state) => out.add(
            state.session?.user.id ?? (isGuest ? localUserId : null),
          ),
          onError: (Object _) {},
        );
        guest = _guestChanges.stream.listen((_) => out.add(userId));
      },
      onCancel: () async {
        await auth?.cancel();
        await guest?.cancel();
      },
    );
    return out.stream;
  }

  @override
  bool get canSignOut => _accountId != null;

  @override
  Stream<Object> get signInErrors => _errors.stream;

  @override
  Future<void> prepareGoogleButton() async {
    if (!kIsWeb) return;
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(clientId: _orNull(Env.googleWebClientId));
      _googleReady = true;
      google.authenticationEvents.listen(_onWebEvent, onError: _onWebError);
    }
    if (_client.auth.currentSession == null) {
      google.attemptLightweightAuthentication()?.ignore();
    }
  }

  /// Fechar a janela do Google, ou o Google não oferecer entrada sem
  /// toque, não é erro para mostrar.
  void _onWebError(Object error) {
    if (error is GoogleSignInException &&
        const {
          GoogleSignInExceptionCode.canceled,
          GoogleSignInExceptionCode.interrupted,
          GoogleSignInExceptionCode.uiUnavailable,
        }.contains(error.code)) {
      return;
    }
    _errors.add(error);
  }

  Future<void> _onWebEvent(GoogleSignInAuthenticationEvent event) async {
    if (event is! GoogleSignInAuthenticationEventSignIn) return;
    if (_client.auth.currentSession != null) return;
    final idToken = event.user.authentication.idToken;
    if (idToken == null) {
      _errors.add(const AuthException('O Google não devolveu o ID token.'));
      return;
    }
    try {
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
    } catch (e) {
      _errors.add(e);
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _orNull(Env.googleIosClientId)
            : null,
        serverClientId: _orNull(Env.googleWebClientId),
      );
      _googleReady = true;
    }

    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException('O Google não devolveu o ID token.');
    }
    final authorization =
        await account.authorizationClient.authorizationForScopes(_scopes) ??
        await account.authorizationClient.authorizeScopes(_scopes);

    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authorization.accessToken,
    );
  }

  @override
  Future<void> signOut() async {
    // No web, sair do Google também desliga a entrada automática, senão o
    // app entraria de novo sozinho logo depois de sair.
    if (_googleReady) {
      await GoogleSignIn.instance.signOut();
    }
    // Sair leva para a entrada, não de volta ao modo sem conta.
    await _prefs.remove(_guestKey);
    await _client.auth.signOut();
  }

  static String? _orNull(String value) => value.isEmpty ? null : value;
}

/// Modo sem backend: um usuário fixo, sem login.
final class LocalAuthRepository implements AuthRepository {
  @override
  bool get isGuest => false;

  @override
  Future<void> continueAsGuest() async {}

  @override
  String? get userId => localUserId;

  @override
  Stream<String?> get userChanges => Stream.value(localUserId);

  @override
  bool get canSignOut => false;

  @override
  Future<void> prepareGoogleButton() async {}

  @override
  Stream<Object> get signInErrors => const Stream.empty();

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}
