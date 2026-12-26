import 'package:outfit_app/data/database/app_database.dart';

/// The id an outfit of [pieceIds] is saved under: sorted, comma-joined.
String savedOutfitId(Iterable<String> pieceIds) =>
    (pieceIds.toList()..sort()).join(',');

List<String> savedOutfitPieceIds(String id) => id.split(',');

class SavedOutfitsRepository {
  SavedOutfitsRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final DateTime Function() _clock;

  /// Saved outfit ids, newest save first, then by id.
  Stream<List<String>> watchIds() =>
      _db.select(_db.savedOutfits).watch().map((rows) {
        final sorted = List<SavedOutfitRow>.of(rows)
          ..sort((a, b) {
            final byNewest = b.savedAt.compareTo(a.savedAt);
            return byNewest != 0 ? byNewest : a.pieceIds.compareTo(b.pieceIds);
          });
        return [for (final row in sorted) row.pieceIds];
      });

  Future<Set<String>> ids() async => {
    for (final row in await _db.select(_db.savedOutfits).get()) row.pieceIds,
  };

  /// Saves the combination once; saving it again moves it to the top.
  Future<void> save(Iterable<String> pieceIds) => _db
      .into(_db.savedOutfits)
      .insertOnConflictUpdate(
        SavedOutfitsCompanion.insert(
          pieceIds: savedOutfitId(pieceIds),
          savedAt: _clock(),
        ),
      );

  Future<void> unsave(String id) =>
      (_db.delete(_db.savedOutfits)..where((t) => t.pieceIds.equals(id))).go();
}
