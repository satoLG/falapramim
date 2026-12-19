import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/audio/media_audio_player.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/boards/data/boards_repository.dart';
import '../features/media/local_storage.dart';
import '../features/media/media_store.dart';
import '../features/media/remote_storage.dart';
import '../features/speech/speech_service.dart';
import '../features/speech/system_tts_engine.dart';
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
  });

  final PowerSyncDatabase db;
  final AuthRepository auth;
  final BoardsRepository boards;
  final MediaStore media;
  final SpeechService speech;
  final SyncController? sync;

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

    return AppServices(
      db: db,
      auth: auth,
      boards: BoardsRepository(db, media, () => auth.userId),
      media: media,
      speech: SpeechService(
        SystemTtsEngine(),
        recorded: MediaAudioPlayer(media),
      ),
      sync: sync,
    );
  }
}
