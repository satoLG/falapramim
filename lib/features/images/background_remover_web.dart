import 'dart:js_interop';
import 'dart:typed_data';

/// `window.falaRecorte`, de web/recorte.js.
@JS('falaRecorte')
external _Recorte? get _recorte;

extension type _Recorte._(JSObject _) implements JSObject {
  external bool get supported;
  external JSPromise<JSBoolean> baixar();
  external JSPromise<JSUint8Array?> recortar(JSUint8Array bytes);
  external JSPromise<_Drawing?> desenhar(JSUint8Array bytes);
}

extension type _Drawing._(JSObject _) implements JSObject {
  external JSUint8Array get bytes;
  external String get type;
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

bool canDraw() => _recorte?.supported ?? false;

Future<({Uint8List bytes, String type})?> drawing(Uint8List image) async {
  final r = _recorte;
  if (r == null) return null;
  final d = await r.desenhar(image.toJS).toDart;
  if (d == null) return null;
  return (bytes: d.bytes.toDart, type: d.type);
}
