/// Vozes neurais do Google (Chirp 3 HD) oferecidas no app (id → nome).
const neuralVoices = <String, String>{
  'pt-BR-Chirp3-HD-Kore': 'Kore',
  'pt-BR-Chirp3-HD-Aoede': 'Aoede',
  'pt-BR-Chirp3-HD-Charon': 'Charon',
};

/// Uma voz oferecida pelo aparelho (ou pelo navegador, no web).
final class TtsVoice {
  const TtsVoice({required this.name, required this.locale, String? id})
    : id = id ?? name;

  /// Identifica a voz sem ambiguidade (no web, o `voiceURI`). Duas vozes
  /// podem ter o mesmo nome, como a Luciana compacta e a aprimorada.
  final String id;

  /// Nome para mostrar.
  final String name;

  /// Idioma e região, como o aparelho informa (`pt-BR`, `pt_BR`...).
  final String locale;

  /// Idioma normalizado com hífen: `pt-BR`.
  String get tag => locale.replaceAll('_', '-');

  bool get isPortuguese => tag.toLowerCase().startsWith('pt');
  bool get isBrazilian => tag.toLowerCase() == 'pt-br';

  @override
  bool operator ==(Object other) =>
      other is TtsVoice && other.id == id && other.locale == locale;

  @override
  int get hashCode => Object.hash(id, locale);
}

/// Voz e velocidade escolhidas neste aparelho.
final class VoiceSettings {
  const VoiceSettings({
    this.voiceName,
    this.voiceLocale,
    this.speed = 0.9,
    this.neural = true,
    this.neuralVoice = defaultNeuralVoice,
    this.leadInMs = defaultLeadInMs,
  });

  /// Id da voz escolhida ([TtsVoice.id]); nulo = o app escolhe a melhor
  /// em pt-BR.
  final String? voiceName;
  final String? voiceLocale;

  /// Multiplicador da velocidade normal do aparelho (0,5 a 1,5).
  final double speed;

  /// Usar a fala gerada por voz neural (Google) quando o card tiver.
  final bool neural;

  /// Voz neural usada para gerar falas novas (ver [neuralVoices]).
  final String neuralVoice;

  static const defaultNeuralVoice = 'pt-BR-Chirp3-HD-Kore';

  /// Folga de silêncio, em milissegundos, antes das falas geradas (MP3):
  /// o som do aparelho leva um instante para começar a sair e, sem folga,
  /// o começo da palavra some. Menos folga = som mais imediato. Vale para
  /// todos os cards.
  final int leadInMs;

  static const defaultLeadInMs = 100;
  static const maxLeadInMs = 300;

  static const minSpeed = 0.5;
  static const maxSpeed = 1.5;

  VoiceSettings copyWith({
    double? speed,
    bool? neural,
    String? neuralVoice,
    int? leadInMs,
  }) => VoiceSettings(
    voiceName: voiceName,
    voiceLocale: voiceLocale,
    speed: speed ?? this.speed,
    neural: neural ?? this.neural,
    neuralVoice: neuralVoice ?? this.neuralVoice,
    leadInMs: leadInMs ?? this.leadInMs,
  );

  VoiceSettings withVoice(TtsVoice? voice) => VoiceSettings(
    voiceName: voice?.id,
    voiceLocale: voice?.locale,
    speed: speed,
    neural: neural,
    neuralVoice: neuralVoice,
    leadInMs: leadInMs,
  );
}

/// A melhor voz em português do Brasil entre as do aparelho: vozes
/// aprimoradas primeiro, depois as conhecidas por soarem bem. Sem pt-BR,
/// qualquer português; sem português, nenhuma.
TtsVoice? pickBestVoice(List<TtsVoice> voices) {
  int score(TtsVoice v) {
    final name = '${v.name} ${v.id}'.toLowerCase();
    var s = 0;
    if (v.isBrazilian) s += 100;
    if (!v.isPortuguese) s -= 1000;
    if (name.contains('aprimorad') ||
        name.contains('enhanced') ||
        name.contains('premium') ||
        name.contains('natural') ||
        name.contains('neural')) {
      s += 30;
    }
    if (name.contains('luciana') ||
        name.contains('francisca') ||
        name.contains('google')) {
      s += 10;
    }
    // Vozes de efeito do iOS (Rocko, Grandma...) soam mal para fala comum.
    for (final odd in ['rocko', 'grandma', 'grandpa', 'eddy', 'flo', 'reed',
        'sandy', 'shelley']) {
      if (name.contains(odd)) s -= 20;
    }
    return s;
  }

  final portuguese = voices.where((v) => v.isPortuguese).toList();
  if (portuguese.isEmpty) return null;
  portuguese.sort((a, b) => score(b).compareTo(score(a)));
  return portuguese.first;
}

/// Tira vozes repetidas (mesmo id), mantendo a ordem. Se sobrarem nomes
/// iguais com ids diferentes, numera para dar para distinguir na lista.
List<TtsVoice> uniqueVoices(Iterable<TtsVoice> voices) {
  final seen = <String>{};
  final unique = [
    for (final v in voices)
      if (seen.add('${v.id}|${v.locale}')) v,
  ];
  final counts = <String, int>{};
  for (final v in unique) {
    counts.update('${v.name}|${v.tag}', (n) => n + 1, ifAbsent: () => 1);
  }
  final index = <String, int>{};
  return [
    for (final v in unique)
      if ((counts['${v.name}|${v.tag}'] ?? 1) > 1)
        TtsVoice(
          id: v.id,
          locale: v.locale,
          name:
              '${v.name} ${index.update('${v.name}|${v.tag}', (n) => n + 1, ifAbsent: () => 1)}',
        )
      else
        v,
  ];
}

/// Um jeito de transformar texto em fala.
///
/// Hoje só existe a voz do sistema (`SystemTtsEngine`, funciona offline).
/// Uma voz Piper no aparelho (sherpa_onnx) ou áudio gerado no servidor
/// entram como novas implementações desta interface.
abstract interface class TtsEngine {
  /// Fala [text] e termina quando a fala acaba, é interrompida ou falha.
  Future<void> speak(String text);
  Future<void> stop();

  /// Vozes disponíveis no aparelho.
  Future<List<TtsVoice>> voices();

  /// Aplica voz e velocidade. Sem voz escolhida, usa [pickBestVoice].
  /// Devolve a voz que ficou em uso (ou nula, se o aparelho não informou).
  Future<TtsVoice?> configure(VoiceSettings settings);
}

/// Tempo máximo esperando uma fala acabar. Alguns navegadores não avisam o
/// fim; sem limite, o app acharia que ainda está falando.
Duration speechTimeout(String text, double speed) => Duration(
  milliseconds: (2500 + text.length * 140 / speed.clamp(0.5, 1.5)).round(),
);
