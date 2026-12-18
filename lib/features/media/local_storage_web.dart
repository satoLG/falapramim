import 'package:powersync/attachments/attachments.dart';

/// Web: o PowerSync ainda não traz armazenamento de arquivos para o
/// navegador, então a cópia vive na memória enquanto a aba está aberta.
/// Próximo passo: um LocalStorage sobre OPFS ou IndexedDB.
Future<LocalStorage> createLocalMediaStorage() async => LocalStorage.inMemory();
