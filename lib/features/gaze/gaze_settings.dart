import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme_mode.dart';

/// Ajustes do rastreio ocular (Rastreamento Ocular do iPhone e do iPad,
/// rastreador externo, mouse). Ficam salvos só neste aparelho, porque
/// dependem de quem usa e de como.
final class GazeSettings {
  const GazeSettings({
    this.tracking = false,
    this.dwellMs = defaultDwellMs,
    this.lock = false,
    this.spacing = minSpacing,
  });

  /// Modo rastreio ocular: botões maiores e mais afastados, e o app fala o
  /// card quando o ponteiro para em cima dele por [dwellMs]. A fala por
  /// permanência do app só age com ponteiro que passa por cima sem tocar
  /// (mouse, rastreador no iPad, Controle Ocular no Windows); no iPhone
  /// quem faz isso é a Permanência do sistema, que vira um toque comum.
  final bool tracking;
  final int dwellMs;

  /// Fora do modo de edição, os botões da barra só agem segurando
  /// ([holdTime]) e somem os que apagam ou criam: um olhar parado faz só
  /// um toque curto e não consegue editar nem apagar nada.
  final bool lock;

  /// Espaço entre os cards, em degraus de 12 pixels.
  final int spacing;

  static const defaultDwellMs = 1200;
  static const minDwellMs = 500;
  static const maxDwellMs = 3000;
  static const dwellStepMs = 250;

  static const minSpacing = 1;
  static const maxSpacing = 4;

  /// Quanto tempo segurar um botão travado.
  static const holdTime = Duration(milliseconds: 1200);

  Duration get dwellTime => Duration(milliseconds: dwellMs);

  /// Espaço entre os cards, em pixels lógicos.
  double get gap => 12.0 * spacing;

  GazeSettings copyWith({
    bool? tracking,
    int? dwellMs,
    bool? lock,
    int? spacing,
  }) => GazeSettings(
    tracking: tracking ?? this.tracking,
    dwellMs: (dwellMs ?? this.dwellMs).clamp(minDwellMs, maxDwellMs),
    lock: lock ?? this.lock,
    spacing: (spacing ?? this.spacing).clamp(minSpacing, maxSpacing),
  );
}

class GazeSettingsController extends Notifier<GazeSettings> {
  // Chave antiga mantida: o modo nasceu como "falar ao parar o olhar".
  static const _tracking = 'gaze_dwell';
  static const _dwellMs = 'gaze_dwell_ms';
  static const _lock = 'gaze_lock';
  static const _spacing = 'gaze_spacing';

  @override
  GazeSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return const GazeSettings().copyWith(
      tracking: prefs?.getBool(_tracking),
      dwellMs: prefs?.getInt(_dwellMs),
      lock: prefs?.getBool(_lock),
      spacing: prefs?.getInt(_spacing),
    );
  }

  void setTracking(bool on) => _apply(state.copyWith(tracking: on));
  void setDwellMs(int ms) => _apply(state.copyWith(dwellMs: ms));
  void setLock(bool on) => _apply(state.copyWith(lock: on));
  void setSpacing(int value) => _apply(state.copyWith(spacing: value));

  void _apply(GazeSettings next) {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    prefs.setBool(_tracking, next.tracking);
    prefs.setInt(_dwellMs, next.dwellMs);
    prefs.setBool(_lock, next.lock);
    prefs.setInt(_spacing, next.spacing);
  }
}

final gazeSettingsProvider =
    NotifierProvider<GazeSettingsController, GazeSettings>(
      GazeSettingsController.new,
    );
