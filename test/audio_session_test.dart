import 'package:flutter_test/flutter_test.dart';
import 'package:pranchas/features/audio/audio_session.dart';

void main() {
  late List<String> types;
  late AudioSessionMode mode;

  setUp(() {
    types = [];
    mode = AudioSessionMode(types.add);
  });

  test('tocar usa playback', () {
    mode.forPlayback();
    expect(types, ['playback']);
  });

  test('gravar abre play-and-record e volta para playback ao terminar', () {
    mode
      ..forPlayback()
      ..startRecording()
      ..endRecording();
    expect(types, ['playback', 'play-and-record', 'playback']);
    expect(mode.recording, isFalse);
  });

  test('um som no meio da gravação não fecha o microfone', () {
    mode
      ..startRecording()
      ..forPlayback();
    expect(types, ['play-and-record']);
    expect(mode.recording, isTrue);
  });

  test('terminar sem ter gravado não muda nada', () {
    mode.endRecording();
    expect(types, isEmpty);
  });
}
