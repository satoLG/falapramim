import 'package:logging/logging.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/data/auth_repository.dart';

final _log = Logger('sync');

/// Entrega ao PowerSync o token da sessão do Supabase.
final class SupabaseAuthenticator implements Authenticator {
  SupabaseAuthenticator(this._auth);

  final GoTrueClient _auth;
  bool _refresh = false;

  @override
  Future<String> resolveCredentials(Future<void> abortSignal) async {
    if (_refresh) {
      await _auth.refreshSession();
      _refresh = false;
    }
    final token = _auth.currentSession?.accessToken;
    if (token == null) throw StateError('Sem sessão do Supabase');
    return token;
  }

  @override
  void invalidateCredentials() => _refresh = true;
}

/// Envia ao Supabase as escritas feitas offline, na ordem em que aconteceram.
///
/// Erros de dados ou de permissão não se resolvem tentando de novo, então a
/// transação é descartada (e registrada no log) para não travar a fila.
/// Falhas de rede sobem como exceção e o PowerSync tenta mais tarde.
MutationUploader supabaseUploader(SupabaseClient client) {
  return MutationUploader((db) async {
    final tx = await db.getNextCrudTransaction();
    if (tx == null) return;

    try {
      for (final op in tx.crud) {
        final table = client.from(op.table);
        final data = withOwner(op.opData, client.auth.currentUser?.id);
        switch (op.op) {
          case UpdateType.put:
            await table.upsert({...?data, 'id': op.id});
          case UpdateType.patch:
            await table.update(data ?? const {}).eq('id', op.id);
          case UpdateType.delete:
            await table.delete().eq('id', op.id);
        }
      }
      await tx.complete();
    } on PostgrestException catch (e) {
      if (isPermanentUploadError(e.code)) {
        _log.severe('Escrita descartada (${e.code}): ${e.message}');
        await tx.complete();
        return;
      }
      rethrow;
    }
  });
}

/// O que foi criado sem conta tem dono [localUserId]; ao subir, passa a
/// ser da conta que entrou.
Map<String, dynamic>? withOwner(Map<String, dynamic>? data, String? userId) {
  if (data == null || userId == null) return data;
  if (data['owner_id'] != localUserId) return data;
  return {...data, 'owner_id': userId};
}

/// Códigos do Postgres que indicam erro de dados (22xxx), de restrição
/// (23xxx) ou de permissão/RLS (42501).
bool isPermanentUploadError(String? code) {
  if (code == null) return false;
  return RegExp(r'^(22...|23...|42501)$').hasMatch(code);
}
