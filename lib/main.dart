import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'app.dart';
import 'core/app_services.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Logger.root.level = kDebugMode ? Level.FINE : Level.INFO;
  Logger.root.onRecord.listen((r) {
    debugPrint('[${r.loggerName}] ${r.level.name}: ${r.message}');
  });

  final services = await AppServices.init();

  runApp(
    ProviderScope(
      overrides: [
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
