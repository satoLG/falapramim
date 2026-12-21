import 'dart:js_interop';
import 'dart:typed_data';

/// `window.falaRecorte`, de web/recorte.js.
@JS('falaRecorte')
external _Recorte? get _recorte;

extension type _Recorte._(JSObject _) implements JSObject {
  external bool get supported;
  external JSPromise<JSBoolean> baixar();
  external JSPromise<JSUint8Array?> recortar(JSUint8Array bytes);
}

Future<bool> prepareCutout() async {
  final r = _recorte;
  if (r == null || !r.supported) return false;
  return (await r.baixar().toDart).toDart;
}

Future<Uint8List?> cutout(Uint8List image) async {
  final r = _recorte;
  if (r == null) return null;
  return (await r.recortar(image.toJS).toDart)?.toDart;
}
