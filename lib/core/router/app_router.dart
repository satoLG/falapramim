import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/sign_in_page.dart';
import '../../features/boards/presentation/board_page.dart';
import '../../features/boards/presentation/boards_page.dart';
import '../ui/mascot_help.dart';
import '../ui/mascot_preview_page.dart';

GoRouter createRouter(AuthRepository auth) {
  final refresh = _StreamListenable(auth.userChanges);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    observers: [mascotRouteObserver],
    redirect: (context, state) {
      final signedIn = auth.userId != null;
      if (state.matchedLocation == '/mascote') return null;
      final atLogin = state.matchedLocation == '/entrar';
      if (!signedIn) return atLogin ? null : '/entrar';
      // Sem conta, a entrada abre para ligar uma conta do Google.
      if (atLogin && !auth.isGuest) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/entrar', builder: (_, _) => const SignInPage()),
      GoRoute(path: '/mascote', builder: (_, _) => const MascotPreviewPage()),
      GoRoute(
        path: '/',
        builder: (_, _) => const BoardsPage(),
        routes: [
          GoRoute(
            path: 'prancha/:id',
            builder: (_, state) => BoardPage(
              boardId: state.pathParameters['id']!,
              startEditing: state.uri.queryParameters['editar'] == '1',
            ),
          ),
        ],
      ),
    ],
  );
}

final class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
