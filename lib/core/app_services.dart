import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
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
import 'boot_stage.dart';
import 'config/env.dart';
import 'db/database.dart';
import 'web/auth_url.dart';
import 'web/login_handoff.dart';

final _log = Logger('AppServices');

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
      // O retorno do login (OAuth) fica por conta do app, não da biblioteca:
      // no Safari do iPhone a troca automática do código travava a abertura
      // (tela preta, com o ?code= ainda no endereço). O código sai do
      // endereço antes de tudo, para recarregar nunca reusar um código gasto,
      // e a troca tem limite de tempo: no pior caso o app abre na tela de
      // entrar.
      final loginCode = kIsWeb ? loginCodeFrom(Uri.base) : null;
      clearAuthParamsFromUrl();
      enterBootStage('Supabase');
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabasePublishableKey,
        authOptions: FlutterAuthClientOptions(detectSessionInUri: !kIsWeb),
      );
      final client = supabase = Supabase.instance.client;
      if (kIsWeb) {
        listenForLoginHandoff(
          exchange: (code) => client.auth
              .exchangeCodeForSession(code)
              .timeout(const Duration(seconds: 15)),
          recover: client.auth.recoverSession,
          signedIn: () => client.auth.currentSession != null,
        );
      }
      if (loginCode != null) {
        enterBootStage('login');
        try {
          await client.auth
              .exchangeCodeForSession(loginCode)
              .timeout(const Duration(seconds: 15));
        } catch (e) {
          _log.warning('Login não concluído: $e');
        }
      }
    }

    enterBootStage('banco local');
    final db = await openDatabase(withBackend: withBackend);
    final AuthRepository auth = supabase != null
        ? SupabaseAuthRepository(
            supabase,
            // No app instalado o login abre por cima e esta tela continua
            // aberta, usando o banco: fechar só numa aba comum, que sai
            // da página.
            beforeRedirect: isInstalledWebApp() ? null : db.close,
          )
        : LocalAuthRepository();

    enterBootStage('arquivos');
    final media = MediaStore(
      db: db,
      local: await createLocalMediaStorage(),
      remote: supabase != null
          ? SupabaseRemoteStorage(supabase, bucket: Env.mediaBucket)
          : LocalOnlyRemoteStorage(),
    );

    enterBootStage('sincronização');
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
