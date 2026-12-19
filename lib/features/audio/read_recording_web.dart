import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// No navegador a gravação fica na memória; o caminho é ignorado.
Future<String> newRecordingPath() async => '';

/// Lê a gravação (um blob URL no navegador) e libera a memória.
Future<Uint8List> readRecording(String blobUrl) async {
  final response = await web.window.fetch(blobUrl.toJS).toDart;
  final buffer = await response.arrayBuffer().toDart;
  web.URL.revokeObjectURL(blobUrl);
  return buffer.toDart.asUint8List();
}
