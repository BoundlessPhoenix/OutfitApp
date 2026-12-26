import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/app_database.dart';
import 'package:outfit_app/data/saved_outfits_repository.dart';

import '../helpers/test_app.dart';

void main() {
  late AppDatabase db;
  late SavedOutfitsRepository repo;
  late DateTime now;

  setUp(() {
    db = openTestDatabase();
    now = DateTime.utc(2026, 12, 18, 9);
    repo = SavedOutfitsRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  test('saves a combination once, newest first, then by id', () async {
    await repo.save(['b', 'a']);
    // Stored as ".123Z" and ".123001Z": text order is the reverse of time order.
    now = now.add(const Duration(milliseconds: 123));
    await repo.save(['c']);
    now = now.add(const Duration(microseconds: 1));
    await repo.save(['a', 'b']);
    expect(await repo.watchIds().first, ['a,b', 'c']);
    expect(await repo.ids(), {'a,b', 'c'});

    now = now.add(const Duration(seconds: 1));
    await repo.save(['z']);
    await repo.save(['y']);
    expect(await repo.watchIds().first, ['y', 'z', 'a,b', 'c']);
  });

  test('unsave removes only its outfit; an unknown id does nothing', () async {
    await repo.save(['a']);
    await repo.save(['b']);

    await repo.unsave('a');
    await repo.unsave('nope');

    expect(await repo.watchIds().first, ['b']);
  });
}
