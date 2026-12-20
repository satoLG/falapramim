import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _channelName = 'falapramim-login';
const _codePrefix = 'code:';

void listen({
  required Future<void> Function(String code) exchange,
  required Future<void> Function(String session) recover,
  required bool Function() signedIn,
}) {
  final channel = web.BroadcastChannel(_channelName);
  void send(String message) => channel.postMessage(message.toJS);

  channel.onmessage = ((web.MessageEvent event) {
    final data = event.data.dartify();
    if (data is! String) return;
    if (data == 'ping') {
      send('pong');
    } else if (data.startsWith(_codePrefix)) {
      final code = data.substring(_codePrefix.length);
      if (code.isEmpty) return;
      exchange(code).then(
        (_) => send('done'),
        onError: (Object _) => send('failed'),
      );
    }
  }).toJS;

  web.window.addEventListener(
    'storage',
    ((web.StorageEvent event) {
      final key = event.key;
      final session = event.newValue;
      if (key == null || session == null) return;
      if (!key.startsWith('sb-') || !key.endsWith('-auth-token')) return;
      if (signedIn()) return;
      recover(session).ignore();
    }).toJS,
  );
}

bool isInstalledWebApp() =>
    web.window.matchMedia('(display-mode: standalone)').matches;
