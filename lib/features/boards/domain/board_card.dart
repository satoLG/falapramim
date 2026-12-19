/// Como a imagem ocupa o topo do card.
enum ImageFit {
  /// Preenche o topo inteiro; corta o que sobrar. É o padrão.
  cover,

  /// Mostra a imagem inteira, com sobra nas laterais ou em cima e embaixo.
  contain;

  static ImageFit parse(Object? value) =>
      value == 'contain' ? ImageFit.contain : ImageFit.cover;
}

/// Um card da prancha: imagem, texto e o que deve ser falado ao tocar.
final class BoardCard {
  const BoardCard({
    required this.id,
    required this.boardId,
    required this.label,
    this.speechText,
    this.imageId,
    this.imageFit = ImageFit.cover,
    this.audioId,
    this.ttsAudioId,
    this.ttsKey,
    this.color,
    this.position = 0,
  });

  final String id;
  final String boardId;
  final String label;

  /// Texto falado no lugar de [label], quando diferente (ex.: "Eu quero água").
  final String? speechText;
  final String? imageId;
  final ImageFit imageFit;
  final String? audioId;

  /// Fala gerada por voz neural e o que foi usado para gerá-la
  /// (`voz|texto`, ver [neuralKey]).
  final String? ttsAudioId;
  final String? ttsKey;

  /// Cor de fundo em ARGB hexadecimal (ex.: `FFFFE082`).
  final String? color;
  final int position;

  factory BoardCard.fromRow(Map<String, Object?> row) => BoardCard(
    id: row['id'] as String,
    boardId: row['board_id'] as String,
    label: (row['label'] as String?) ?? '',
    speechText: row['speech_text'] as String?,
    imageId: row['image_id'] as String?,
    imageFit: ImageFit.parse(row['image_fit']),
    audioId: row['audio_id'] as String?,
    ttsAudioId: row['tts_audio_id'] as String?,
    ttsKey: row['tts_key'] as String?,
    color: row['color'] as String?,
    position: (row['position'] as int?) ?? 0,
  );

  String get spokenText {
    final custom = speechText?.trim();
    return (custom == null || custom.isEmpty) ? label : custom;
  }

  /// A fala neural ainda corresponde ao texto atual do card.
  bool get hasFreshNeural =>
      ttsAudioId != null && neuralKeyText(ttsKey) == spokenText;

  int? get colorValue {
    final hex = color;
    if (hex == null) return null;
    return int.tryParse(hex, radix: 16);
  }
}

/// Chave da fala neural: a voz e o texto usados para gerá-la.
String neuralKey(String voice, String text) => '$voice|$text';

/// Voz de uma chave de fala neural.
String? neuralKeyVoice(String? key) {
  if (key == null) return null;
  final i = key.indexOf('|');
  return i < 0 ? null : key.substring(0, i);
}

/// Texto de uma chave de fala neural.
String? neuralKeyText(String? key) {
  if (key == null) return null;
  final i = key.indexOf('|');
  return i < 0 ? null : key.substring(i + 1);
}
