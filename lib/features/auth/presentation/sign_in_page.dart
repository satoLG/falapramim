import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../data/auth_repository.dart';
import '../../../core/theme/theme_mode.dart';
import '../../../core/ui/app_logo.dart';
import '../../../core/ui/app_icon.dart';
import 'google_web_button.dart';

class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  bool _busy = false;

  /// Web: o botão do Google só aparece depois de pronto.
  late final Future<void> _googleReady;

  /// Criado uma vez: o Google desenha o botão ao criar o widget.
  final Widget _googleButton = googleWebButton();
  StreamSubscription<Object>? _errors;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    _googleReady = auth.prepareGoogleButton();
    _errors = auth.signInErrors.listen(_showError);
  }

  @override
  void dispose() {
    _errors?.cancel();
    super.dispose();
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Não deu para entrar: $error')));
  }

  Future<void> _continueAsGuest() async {
    setState(() => _busy = true);
    await ref.read(authProvider).continueAsGuest();
    // Sem conta a entrada continua liberada (para ligar o Google depois),
    // então o redirecionamento não tira daqui sozinho.
    if (mounted) context.go('/');
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider).signInWithGoogle();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Entrou com Google a partir do modo sem conta: a entrada fica
    // liberada para quem não tem conta, então sai daqui por conta própria.
    ref.listen(userIdProvider, (_, next) {
      final id = next.value;
      if (id != null && id != localUserId) context.go('/');
    });
    return Scaffold(
      appBar: AppBar(actions: const [ThemeModeButton(), SizedBox(width: 8)]),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(),
              const SizedBox(height: 20),
              Text(
                'Fala pra mim',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 48),
              if (kIsWeb)
                SizedBox(
                  width: 300,
                  height: 56,
                  child: FutureBuilder<void>(
                    future: _googleReady,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Text('Não deu para carregar o login: '
                              '${snapshot.error}'),
                        );
                      }
                      // A mesma instância sempre: trocar o tema não
                      // recria o botão do Google.
                      return _googleButton;
                    },
                  ),
                )
              else
                FilledButton.icon(
                  onPressed: _busy ? null : _signIn,
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const AppIcon(AppIcons.logIn, size: 20),
                  label: const Text('Entrar com Google'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(260, 56),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: _busy ? null : _continueAsGuest,
                style: TextButton.styleFrom(
                  minimumSize: const Size(260, 48),
                  textStyle: const TextStyle(fontSize: 16),
                ),
                child: const Text('Usar sem conta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
