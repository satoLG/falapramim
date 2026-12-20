import 'auth_url_stub.dart' if (dart.library.js_interop) 'auth_url_web.dart';

/// Parâmetros que o retorno do login (OAuth) põe no endereço.
const authUrlParameters = {
  'code',
  'access_token',
  'refresh_token',
  'error',
  'error_code',
  'error_description',
};

/// Tira do endereço da página os parâmetros do retorno do login, sem criar
/// entrada nova no histórico. Assim, reabrir ou recarregar a aba não tenta
/// usar de novo um código de login já gasto. Fora do web, não faz nada.
void clearAuthParamsFromUrl() => clearAuthParams(authUrlParameters);

/// Código de login (OAuth PKCE) que voltou no endereço, se houver.
String? loginCodeFrom(Uri uri) {
  final code = uri.queryParameters['code'];
  return code == null || code.isEmpty ? null : code;
}

/// Recarrega o app no endereço sem os parâmetros de login. Fora do web,
/// não faz nada.
void reloadWithoutAuthParams() => reloadClean(authUrlParameters);

/// Endereço sem os parâmetros de login (query e fragmento), ou `null` se
/// não havia nenhum.
Uri? withoutAuthParams(Uri uri, Set<String> keys) {
  final query = Map.of(uri.queryParameters)
    ..removeWhere((k, _) => keys.contains(k));
  final hasInQuery = query.length != uri.queryParameters.length;
  final fragment = uri.fragment;
  final fragmentIsParams = fragment.contains('=') && !fragment.startsWith('/');
  final fragmentParams = fragmentIsParams
      ? Uri.splitQueryString(fragment)
      : const <String, String>{};
  final hasInFragment = fragmentParams.keys.any(keys.contains);
  if (!hasInQuery && !hasInFragment) return null;
  final q = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
  final f = (hasInFragment || fragment.isEmpty) ? '' : '#$fragment';
  return Uri.parse('${uri.scheme}://${uri.authority}${uri.path}$q$f');
}
