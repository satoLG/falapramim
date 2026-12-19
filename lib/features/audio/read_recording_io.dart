import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Caminho temporário para a próxima gravação.
Future<String> newRecordingPath() async {
  final dir = await getTemporaryDirectory();
  final stamp = DateTime.now().microsecondsSinceEpoch;
  return p.join(dir.path, 'card_audio_$stamp.m4a');
}

/// Lê a gravação terminada e apaga o arquivo temporário.
Future<Uint8List> readRecording(String path) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  try {
    await file.delete();
  } on FileSystemException {
    // Arquivo temporário; o sistema limpa depois.
  }
  return bytes;
}
