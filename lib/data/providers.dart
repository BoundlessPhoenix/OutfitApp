import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';
import 'package:outfit_app/data/settings_repository.dart';
import 'package:outfit_app/data/storage/app_storage.dart';
import 'package:outfit_app/data/storage/cutout_runner.dart';
import 'package:outfit_app/data/wardrobe_repository.dart';
import 'package:outfit_app/domain/clothing_item.dart';

/// Overridden in `bootstrap()` (and by tests).
final appStorageProvider = Provider<AppStorage>(
  (ref) => throw UnimplementedError('appStorageProvider must be overridden'),
);

/// Overridden in `bootstrap()` (and by tests).
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('appDatabaseProvider must be overridden'),
);

final wardrobeRepositoryProvider = Provider<WardrobeRepository>(
  (ref) => WardrobeRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(appStorageProvider),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(appDatabaseProvider)),
);

final savedOutfitsRepositoryProvider = Provider<SavedOutfitsRepository>(
  (ref) => SavedOutfitsRepository(ref.watch(appDatabaseProvider)),
);

final cutoutRunnerProvider = Provider<CutoutRunner>(
  (ref) => CutoutRunner(ref.watch(appStorageProvider)),
);

/// Every piece, in body order then newest first; starts the launch's analysis backfill.
final wardrobeItemsProvider = StreamProvider<List<ClothingItem>>((ref) {
  final repository = ref.watch(wardrobeRepositoryProvider);
  unawaited(repository.analyzePieces());
  return repository.watchItems();
});

/// Maps a stored relative path to an image; tests swap in memory images.
final pieceImageProvider = Provider<ImageProvider<Object> Function(String)>((
  ref,
) {
  final storage = ref.watch(appStorageProvider);
  return (relativePath) => FileImage(File(storage.absolute(relativePath)));
});

/// Whether any piece still needs a type, so it's left out of outfits.
final hasUntypedPiecesProvider = Provider<bool>(
  (ref) => ref.watch(
    wardrobeItemsProvider.select(
      (items) => items.value?.any((item) => item.type == null) ?? false,
    ),
  ),
);
