import 'dart:math';

import 'package:outfit_app/data/database/app_database.dart';

/// Small key/value settings, such as the saved outfit sequence.
class SettingsRepository {
  SettingsRepository(this._db, {Random? random})
    : _random = random ?? Random.secure();

  static const outfitSeedKey = 'outfits.seed';
  static const outfitIndexKey = 'outfits.index';

  final AppDatabase _db;
  final Random _random;

  /// The saved 32-bit outfit seed, created on first use.
  Future<int> getOrCreateOutfitSeed() => _db.transaction(() async {
    final existing = await _read(outfitSeedKey);
    final parsed = existing == null ? null : int.tryParse(existing);
    if (parsed != null) return parsed;
    final seed = _random.nextInt(1 << 32);
    await _write(outfitSeedKey, '$seed');
    return seed;
  });

  Future<int> outfitIndex() async {
    final stored = await _read(outfitIndexKey);
    return (stored == null ? null : int.tryParse(stored)) ?? 0;
  }

  Future<void> setOutfitIndex(int index) {
    if (index < 0) throw RangeError.value(index, 'index');
    return _write(outfitIndexKey, '$index');
  }

  Future<String?> _read(String key) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _write(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
}
