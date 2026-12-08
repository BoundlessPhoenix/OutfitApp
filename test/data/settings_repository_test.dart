import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/settings_repository.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late File file;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('settings_repo_test');
    file = File(p.join(root.path, 'outfit_app.sqlite'));
  });

  tearDown(() => root.delete(recursive: true));

  test('the seed is created once and survives a reopen', () async {
    final first = AppDatabase(NativeDatabase(file));
    final seed = await SettingsRepository(first).getOrCreateOutfitSeed();
    expect(seed, inInclusiveRange(0, 0xFFFFFFFF));
    expect(await SettingsRepository(first).getOrCreateOutfitSeed(), seed);
    await first.close();

    final reopened = AppDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    expect(await SettingsRepository(reopened).getOrCreateOutfitSeed(), seed);
  });

  test('concurrent first calls agree on one seed', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SettingsRepository(db, random: Random(1));

    final seeds = await Future.wait([
      repo.getOrCreateOutfitSeed(),
      repo.getOrCreateOutfitSeed(),
    ]);

    expect(seeds[0], seeds[1]);
  });

  test('the index starts at 0 and round-trips across a reopen', () async {
    final first = AppDatabase(NativeDatabase(file));
    final repo = SettingsRepository(first);
    expect(await repo.outfitIndex(), 0);
    await repo.setOutfitIndex(41);
    await repo.setOutfitIndex(42);
    expect(await repo.outfitIndex(), 42);
    await first.close();

    final reopened = AppDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    expect(await SettingsRepository(reopened).outfitIndex(), 42);
  });

  test('a negative index is rejected', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    expect(() => SettingsRepository(db).setOutfitIndex(-1), throwsRangeError);
  });
}
