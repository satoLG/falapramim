import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Muda `navigator.audioSession.type`, onde existe (Safari 16.4+).
void setAudioSessionType(String type) {
  final session = web.window.navigator.getProperty<JSObject?>(
    'audioSession'.toJS,
  );
  session?.setProperty('type'.toJS, type.toJS);
}
