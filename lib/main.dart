import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_services.dart';
import 'core/providers.dart';
import 'core/theme/theme_mode.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Logger.root.level = kDebugMode ? Level.FINE : Level.INFO;
  Logger.root.onRecord.listen((r) {
    debugPrint('[${r.loggerName}] ${r.level.name}: ${r.message}');
  });

  final services = await AppServices.init();
  final preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        databaseProvider.overrideWithValue(services.db),
        authProvider.overrideWithValue(services.auth),
        boardsRepositoryProvider.overrideWithValue(services.boards),
        mediaStoreProvider.overrideWithValue(services.media),
        speechProvider.overrideWithValue(services.speech),
      ],
      child: const PranchasApp(),
    ),
  );
}
