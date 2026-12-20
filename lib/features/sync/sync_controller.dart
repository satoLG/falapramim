import 'dart:async';

import 'package:logging/logging.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../auth/data/auth_repository.dart';
import '../media/media_store.dart';
import 'supabase_connector.dart';

final _log = Logger('sync');

/// Liga a sincronização quando alguém entra e desliga (limpando o banco
/// local) quando sai, para que a troca de conta não misture dados.
final class SyncController {
  SyncController({
    required this._db,
    required this._auth,
    required this._media,
    this._supabase,
  });

  final PowerSyncDatabase _db;
  final AuthRepository _auth;
  final MediaStore _media;
  final SupabaseClient? _supabase;

  StreamSubscription<String?>? _subscription;
  String? _activeUser;

  void start() {
    _subscription = _auth.userChanges.listen(
      (userId) => unawaited(_onUser(userId)),
    );
  }

  Future<void> _onUser(String? userId) async {
    if (userId == _activeUser) return;
    final previous = _activeUser;
    _activeUser = userId;

    try {
      if (previous != null) {
        await _media.stop();
        if (_supabase != null) {
          await _db.disconnectAndClear();
          await _media.clearLocal();
        }
      }
      if (userId == null) return;

      final supabase = _supabase;
      if (supabase != null) {
        await _db.connect(
          connector: ConnectRequest(
            endpoint: Env.powersyncUrl,
            authenticator: SupabaseAuthenticator(supabase.auth),
            uploader: supabaseUploader(supabase),
          ),
        );
      }
      await _media.start();
    } catch (e, s) {
      _log.severe('Falha ao trocar de sessão', e, s);
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _media.stop();
  }
}
