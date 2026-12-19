import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/audio/media_audio_player.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/boards/data/boards_repository.dart';
import '../features/media/local_storage.dart';
import '../features/media/media_store.dart';
import '../features/media/remote_storage.dart';
import '../features/speech/speech_service.dart';
import '../features/speech/device_tts.dart';
import '../features/speech/neural_voice.dart';
import '../features/sync/sync_controller.dart';
import 'config/env.dart';
import 'db/database.dart';
import 'web/auth_url.dart';

/// Tudo o que o app precisa, montado uma vez na inicialização.
final class AppServices {
  AppServices({
    required this.db,
    required this.auth,
    required this.boards,
    required this.media,
    required this.speech,
    required this.sync,
    this.neural,
  });

  final PowerSyncDatabase db;
  final AuthRepository auth;
  final BoardsRepository boards;
  final MediaStore media;
  final SpeechService speech;
  final SyncController? sync;

  /// Fala por voz neural; nulo sem backend.
  final NeuralVoiceSync? neural;

  static Future<AppServices> init() async {
    final withBackend = Env.hasBackend;

    SupabaseClient? supabase;
    if (withBackend) {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabasePublishableKey,
      );
      supabase = Supabase.instance.client;
      // O Supabase já trocou o código do login (se havia) pela sessão; o
      // código no endereço agora só atrapalha ao reabrir a aba.
      clearAuthParamsFromUrl();
    }

    final db = await openDatabase(withBackend: withBackend);
    final AuthRepository auth = supabase != null
        ? SupabaseAuthRepository(supabase)
        : LocalAuthRepository();

    final media = MediaStore(
      db: db,
      local: await createLocalMediaStorage(),
      remote: supabase != null
          ? SupabaseRemoteStorage(supabase, bucket: Env.mediaBucket)
          : LocalOnlyRemoteStorage(),
    );

    final sync = SyncController(
      db: db,
      auth: auth,
      media: media,
      supabase: supabase,
    )..start();

    final boards = BoardsRepository(db, media, () => auth.userId);
    final speech = SpeechService(
      createDeviceTts(),
      recorded: MediaAudioPlayer(media),
    );
    return AppServices(
      db: db,
      auth: auth,
      boards: boards,
      media: media,
      speech: speech,
      sync: sync,
      neural: supabase == null
          ? null
          : NeuralVoiceSync(boards, SupabaseNeuralSynth(supabase), speech),
    );
  }
}
