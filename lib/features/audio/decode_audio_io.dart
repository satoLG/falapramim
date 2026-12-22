import 'dart:typed_data';

import 'speech_trim.dart';

/// Fora do navegador só o WAV é lido aqui; AAC e outros voltam nulos.
Future<Pcm?> decodeAudio(Uint8List bytes) async => decodeWav(bytes);
