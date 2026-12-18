import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/providers.dart';
import 'package:outfit_app/features/saved/saved_outfits.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

void main() {
  test('resolves pieces in body order and leaves out a missing one', () async {
    final db = openTestDatabase();
    final repository = FakeWardrobeRepository(db);
    await repository.seed([
      testItem('top', ClothingCategory.top),
      testItem('jeans', ClothingCategory.bottom),
      testItem('boots', ClothingCategory.shoes),
    ]);
    final container = ProviderContainer(
      overrides: testOverrides(db, repository: repository),
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    final saved = container.listen(savedOutfitsProvider, (_, _) {});
    final wearingTop = container.listen(
      savedOutfitsWearingProvider('top'),
      (_, _) {},
    );
    final outfits = container.read(savedOutfitsRepositoryProvider);
    await outfits.save(['boots', 'top', 'jeans']);
    await outfits.save(['top', 'gone']);
    await pumpEventQueue();

    Map<String, List<String>> shown() => {
      for (final o in saved.read().requireValue) o.id: o.outfit.ids,
    };
    expect(shown(), {
      'boots,jeans,top': ['top', 'jeans', 'boots'],
    });
    expect(wearingTop.read(), 1);

    await repository.updateItem('boots', category: ClothingCategory.outerwear);
    await pumpEventQueue();

    expect(shown(), {
      'boots,jeans,top': ['boots', 'top', 'jeans'],
    });
  });
}
