import 'package:web/web.dart' as web;

import 'auth_url.dart';

void clearAuthParams(Set<String> keys) {
  final current = Uri.parse(web.window.location.href);
  final clean = withoutAuthParams(current, keys);
  if (clean == null) return;
  web.window.history.replaceState(
    web.window.history.state,
    '',
    clean.toString(),
  );
}

void reloadClean(Set<String> keys) {
  final current = Uri.parse(web.window.location.href);
  final clean = withoutAuthParams(current, keys) ?? current;
  web.window.location.replace(clean.toString());
}
