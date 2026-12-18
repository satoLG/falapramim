/// Valores passados no build com `--dart-define-from-file=env.json`.
///
/// Sem eles o app roda em modo local: sem login e sem sincronização,
/// com um banco separado só para testar a interface.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const powersyncUrl = String.fromEnvironment('POWERSYNC_URL');
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static const googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  static const mediaBucket = 'media';

  static bool get hasBackend =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      powersyncUrl.isNotEmpty;
}
