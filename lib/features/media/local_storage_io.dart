import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/attachments/attachments.dart';
import 'package:powersync/attachments/io.dart';

/// iOS e Android: arquivos numa pasta do app, que persiste entre aberturas.
Future<LocalStorage> createLocalMediaStorage() async {
  final root = await getApplicationSupportDirectory();
  return IOLocalStorage(Directory(p.join(root.path, 'media')));
}
