import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';

/// Quem está usando o app. `userId` nulo significa ninguém logado.
abstract interface class AuthRepository {
  String? get userId;
  Stream<String?> get userChanges;
  bool get canSignOut;
  Future<void> signInWithGoogle();
  Future<void> signOut();
}

/// Login com Google trocado por uma sessão do Supabase.
///
/// No iOS e Android usa o login nativo (google_sign_in) e entrega o ID token
/// ao Supabase. No web usa o redirecionamento OAuth do próprio Supabase,
/// porque o google_sign_in não abre o login a partir de um botão do app ali.
final class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(
    this._client, {
    Future<void> Function()? beforeRedirect,
  }) : _beforeRedirect = beforeRedirect;

  final SupabaseClient _client;

  /// Chamado antes de sair da página para o login do Google (web). O Safari
  /// guarda a página antiga congelada no histórico; se ela ainda segura o
  /// banco local, a página que volta do login espera por ele para sempre.
  final Future<void> Function()? _beforeRedirect;
  bool _googleReady = false;

  static const _scopes = ['email', 'profile'];

  @override
  String? get userId => _client.auth.currentUser?.id;

  /// Começa pelo usuário atual e segue as mudanças de sessão.
  ///
  /// O fluxo do Supabase repete o último evento para quem chega; se esse
  /// evento foi um erro (ex.: código de login vencido ao reabrir a aba),
  /// quem escuta nunca receberia o usuário logado. Por isso o usuário atual
  /// vem primeiro e erros de login são ignorados aqui.
  @override
  Stream<String?> get userChanges => _userChanges().distinct();

  Stream<String?> _userChanges() async* {
    yield userId;
    yield* _client.auth.onAuthStateChange
        .map((state) => state.session?.user.id)
        .handleError((Object _) {});
  }

  @override
  bool get canSignOut => true;

  @override
  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _beforeRedirect?.call();
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        // Volta para a pasta do app (ex.: GitHub Pages em /falapramim/),
        // sem rota nem query.
        redirectTo: Uri.base.resolve('.').toString(),
      );
      return;
    }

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
    if (!kIsWeb && _googleReady) {
      await GoogleSignIn.instance.signOut();
    }
    await _client.auth.signOut();
  }

  static String? _orNull(String value) => value.isEmpty ? null : value;
}

/// Modo sem backend: um usuário fixo, sem login.
final class LocalAuthRepository implements AuthRepository {
  static const localUserId = 'local';

  @override
  String? get userId => localUserId;

  @override
  Stream<String?> get userChanges => Stream.value(localUserId);

  @override
  bool get canSignOut => false;

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}
