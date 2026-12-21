import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

import '../features/speech/neural_voice.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/boards/data/boards_repository.dart';
import '../features/boards/domain/board.dart';
import '../features/boards/domain/board_card.dart';
import '../features/media/media_store.dart';
import '../features/speech/speech_service.dart';

/// Substituídos em `main.dart` (e nos testes) por instâncias reais.
final authProvider = Provider<AuthRepository>(
  (_) => throw UnimplementedError(),
);
final boardsRepositoryProvider = Provider<BoardsRepository>(
  (_) => throw UnimplementedError(),
);
final mediaStoreProvider = Provider<MediaStore>(
  (_) => throw UnimplementedError(),
);
final speechProvider = Provider<SpeechService>(
  (_) => throw UnimplementedError(),
);
final databaseProvider = Provider<PowerSyncDatabase>(
  (_) => throw UnimplementedError(),
);

/// Quem usa o app agora (id da conta, [localUserId] sem conta, ou nulo).
final userIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(authProvider).userChanges,
);

final boardsProvider = StreamProvider<List<Board>>(
  (ref) => ref.watch(boardsRepositoryProvider).watchBoards(),
);

final boardProvider = StreamProvider.family<Board?, String>(
  (ref, id) => ref.watch(boardsRepositoryProvider).watchBoard(id),
);

final cardsProvider = StreamProvider.family<List<BoardCard>, String>(
  (ref, boardId) => ref.watch(boardsRepositoryProvider).watchCards(boardId),
);

/// Fala por voz neural (Google); nulo sem backend e nos testes.
final neuralVoiceProvider = Provider<NeuralVoiceSync?>((_) => null);

final mediaBytesProvider = StreamProvider.family<Uint8List?, String>(
  (ref, mediaId) => ref.watch(mediaStoreProvider).watch(mediaId),
);

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final db = ref.watch(databaseProvider);
  return db.statusStream;
});
