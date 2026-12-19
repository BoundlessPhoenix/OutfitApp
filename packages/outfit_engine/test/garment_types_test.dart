import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

void main() {
  test('codes are pinned per category, in chip order with Other last', () {
    expect(
      {
        for (final category in ClothingCategory.values)
          category: [for (final type in GarmentType.of(category)) type.code],
      },
      {
        ClothingCategory.top: [
          't-shirt',
          'tank-top',
          'crop-top',
          'polo',
          'casual-shirt',
          'dress-shirt',
          'blouse',
          'sweater',
          'sweatshirt-or-hoodie',
          'sports-top',
          'other',
        ],
        ClothingCategory.bottom: [
          'jeans',
          'chinos-or-khakis',
          'dress-trousers',
          'suit-trousers',
          'shorts',
          'sports-shorts',
          'joggers-or-sweatpants',
          'leggings',
          'mini-skirt',
          'knee-length-skirt',
          'maxi-skirt',
          'other',
        ],
        ClothingCategory.dress: [
          'casual-dress',
          'maxi-dress',
          'work-dress',
          'cocktail-dress',
          'evening-gown',
          'jumpsuit-or-romper',
          'other',
        ],
        ClothingCategory.outerwear: [
          'suit-jacket',
          'blazer-or-sport-coat',
          'cardigan',
          'denim-jacket',
          'leather-jacket',
          'light-jacket',
          'rain-jacket',
          'trench-coat',
          'wool-coat',
          'puffer-or-parka',
          'other',
        ],
        ClothingCategory.shoes: [
          'dress-shoes',
          'loafers',
          'heels',
          'flats',
          'boots',
          'sneakers',
          'sports-shoes',
          'sandals',
          'flip-flops-or-slides',
          'other',
        ],
        ClothingCategory.accessory: [
          'belt',
          'tie',
          'bag',
          'cap-or-beanie',
          'hat',
          'scarf',
          'jewelry-or-watch',
          'sunglasses',
          'other',
        ],
      },
    );
  });

  test('lookup needs the code and its own category', () {
    for (final type in GarmentType.values) {
      expect(GarmentType.lookup(type.category, type.code), same(type));
    }
    expect(GarmentType.lookup(ClothingCategory.top, null), isNull);
    expect(GarmentType.lookup(ClothingCategory.top, 'cape'), isNull);
    expect(GarmentType.lookup(ClothingCategory.shoes, 'jeans'), isNull);
  });

  test('every range fits its label scale', () {
    bool fits(LevelRange range, List<String> labels) =>
        0 <= range.min && range.min <= range.max && range.max < labels.length;
    expect([
      for (final type in GarmentType.values)
        if (!fits(type.level, levelLabels) || !fits(type.warmth, warmthLabels))
          type.name,
      for (final occasion in Occasion.values)
        if (!fits(occasion.level, levelLabels)) occasion.name,
    ], isEmpty);
  });

  test('gap counts the levels between two ranges', () {
    const casual = LevelRange(1, 2);
    expect(casual.gap(const LevelRange(2, 3)), 0);
    expect(casual.gap(const LevelRange(3, 4)), 1);
    expect(const LevelRange(4, 4).gap(casual), 2);
  });
}
