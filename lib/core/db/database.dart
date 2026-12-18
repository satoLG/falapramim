import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';

import 'schema.dart';

/// Abre o banco local. O modo sem backend usa outro arquivo, para que
/// dados de teste nunca entrem na fila de envio de uma conta real.
Future<PowerSyncDatabase> openDatabase({required bool withBackend}) async {
  final name = withBackend ? 'pranchas.db' : 'pranchas-local.db';
  final path = kIsWeb
      ? name
      : p.join((await getApplicationSupportDirectory()).path, name);

  final db = PowerSyncDatabase(schema: appSchema, path: path);
  await db.initialize();
  return db;
}
