import 'dart:async';
import 'dart:collection';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'speech_trim.dart';

/// Toca áudios curtos no navegador pela Web Audio, já decodificados na
/// memória.
///
/// O `<audio>` comum cria um player, carrega e decodifica o arquivo a cada
/// toque; no iPhone isso atrasa o som em uma fração de segundo. Aqui o som
/// é decodificado antes (ao abrir a prancha) e o toque só dispara o
/// buffer pronto.
///
/// Áudios gravados costumam ter um silêncio antes da fala (a pessoa demora
/// a começar). Ao decodificar, o app acha onde a fala começa
/// ([speechStart]) e o toque começa dali, com uma entrada suave. O arquivo
/// salvo não muda.
final class FastAudio {
  FastAudio() {
    // O navegador só libera som depois de um gesto. Todo toque na tela
    // acorda o contexto, antes de o app decidir o que tocar.
    for (final type in const ['pointerdown', 'touchend', 'keydown']) {
      web.document.addEventListener(
        type,
        ((web.Event _) => _wake()).toJS,
        web.AddEventListenerOptions(capture: true, passive: true),
      );
    }
  }

  /// Quantos sons ficam prontos na memória (os mais recentes).
  static const _maxBuffers = 80;

  web.AudioContext? _ctx;
  bool _primed = false;
  final _buffers = LinkedHashMap<String, web.AudioBuffer>();
  final _starts = <String, Duration>{};
  web.AudioBufferSourceNode? _current;
  Completer<void>? _done;

  bool get supported => true;

  web.AudioContext _context() {
    final existing = _ctx;
    if (existing != null) return existing;
    final ctx = web.AudioContext(
      web.AudioContextOptions(latencyHint: 'interactive'.toJS),
    );
    // iPhone: sem isto a Web Audio fica muda com a chave do silencioso.
    final session = web.window.navigator.getProperty<JSObject?>(
      'audioSession'.toJS,
    );
    session?.setProperty('type'.toJS, 'playback'.toJS);
    return _ctx = ctx;
  }

  void _wake() {
    final ctx = _context();
    if (ctx.state != 'running') ctx.resume();
    if (!_primed) {
      // Um som vazio dentro do gesto destrava o áudio em Safari antigo.
      _primed = true;
      final source = ctx.createBufferSource()
        ..buffer = ctx.createBuffer(1, 1, 22050);
      source.connect(ctx.destination);
      source.start();
    }
  }

  bool has(String id) => _buffers.containsKey(id);

  /// Decodifica [bytes] e guarda como [id]. `false` se o navegador não
  /// decodifica esse formato.
  Future<bool> prepare(String id, Uint8List bytes) async {
    if (has(id)) return true;
    try {
      // decodeAudioData consome o buffer: manda uma cópia.
      final copy = Uint8List.fromList(bytes).buffer.toJS;
      final buffer = await _context().decodeAudioData(copy).toDart;
      _buffers[id] = buffer;
      final start = speechStart(_pcmOf(buffer));
      if (start == null) {
        _starts.remove(id);
      } else {
        _starts[id] = start;
      }
      while (_buffers.length > _maxBuffers) {
        _starts.remove(_buffers.keys.first);
        _buffers.remove(_buffers.keys.first);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Esquece o som [id] (para preparar outro com o mesmo nome).
  void forget(String id) {
    _buffers.remove(id);
    _starts.remove(id);
  }

  static Pcm _pcmOf(web.AudioBuffer buffer) {
    final channels = buffer.numberOfChannels;
    if (channels == 1) {
      return (
        samples: buffer.getChannelData(0).toDart,
        sampleRate: buffer.sampleRate.round(),
      );
    }
    final out = Float32List(buffer.length);
    for (var c = 0; c < channels; c++) {
      final data = buffer.getChannelData(c).toDart;
      for (var i = 0; i < out.length; i++) {
        out[i] += data[i] / channels;
      }
    }
    return (samples: out, sampleRate: buffer.sampleRate.round());
  }

  /// Toca o som [id] já preparado e termina quando ele acaba ou é parado.
  Future<void> play(String id, {Duration lead = Duration.zero}) {
    final buffer = _buffers.remove(id);
    if (buffer == null) return Future.value();
    _buffers[id] = buffer; // mais recente por último
    stop();
    final ctx = _context();
    if (ctx.state != 'running') ctx.resume();
    final done = _done = Completer<void>();
    final source = ctx.createBufferSource()..buffer = buffer;
    final when = ctx.currentTime + lead.inMicroseconds / 1e6;
    final skip = _starts[id];
    if (skip == null) {
      source.connect(ctx.destination);
    } else {
      // Entrada suave no ponto do pulo, para não estalar.
      final gain = ctx.createGain();
      final fade = const SpeechTrimConfig().fadeIn.inMicroseconds / 1e6;
      gain.gain
        ..setValueAtTime(0, when)
        ..linearRampToValueAtTime(1, when + fade);
      source.connect(gain);
      gain.connect(ctx.destination);
    }
    source.onended = ((web.Event _) {
      if (!done.isCompleted) done.complete();
    }).toJS;
    _current = source;
    source.start(when, (skip ?? Duration.zero).inMicroseconds / 1e6);
    return done.future;
  }

  void stop() {
    final current = _current;
    _current = null;
    if (current != null) {
      try {
        current.stop();
      } catch (_) {}
    }
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
  }
}
