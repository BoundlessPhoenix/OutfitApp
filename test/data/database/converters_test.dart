import 'package:flutter_test/flutter_test.dart';
import 'package:outfit_app/data/database/converters.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';
import 'package:outfit_engine/outfit_engine.dart';

import '../../helpers/test_app.dart';

void main() {
  group('ClothingCategoryConverter', () {
    const converter = ClothingCategoryConverter();

    // Stored in users' databases: never change these codes.
    const pinned = {
      ClothingCategory.outerwear: 'outerwear',
      ClothingCategory.top: 'top',
      ClothingCategory.dress: 'dress',
      ClothingCategory.bottom: 'bottom',
      ClothingCategory.shoes: 'shoes',
      ClothingCategory.accessory: 'accessory',
    };

    test('every category has a pinned code', () {
      expect(pinned.keys.toSet(), ClothingCategory.values.toSet());
      for (final MapEntry(key: category, value: code) in pinned.entries) {
        expect(converter.toSql(category), code);
        expect(converter.fromSql(code), category);
      }
    });

    test('an unknown code throws', () {
      expect(() => converter.fromSql('hat'), throwsFormatException);
      expect(() => converter.fromSql('Top'), throwsFormatException);
    });
  });

  group('PieceAnalysisConverter', () {
    const converter = PieceAnalysisConverter();

    // Stored in users' databases: never change this format.
    const json =
        '{"colors":[{"l":1223,"a":-4,"b":-318,"share":8200},'
        '{"l":3900,"a":12,"b":40,"share":900}],"edge":643,"strong":173,'
        '"frag":78,"aspect":158,"twoRun":5461,"legs":4755,"profile":"srgb"}';
    final analysis = PieceAnalysis(
      colors: const [
        MeasuredColor(l: 1223, a: -4, b: -318, share: 8200),
        MeasuredColor(l: 3900, a: 12, b: 40, share: 900),
      ],
      edge: 643,
      strong: 173,
      fragmentation: 78,
      aspect: 158,
      twoRun: 5461,
      legs: 4755,
      p3: false,
    );

    test('writes the pinned JSON and reads it back equal', () {
      expect(converter.toSql(analysis), json);
      expect(converter.fromSql(json), analysis);
      expect(converter.fromSql(json).hashCode, analysis.hashCode);
      expect(converter.toSql(null), isNull);
      expect(converter.fromSql(null), isNull);
    });

    test('a change to any value reads back unequal', () {
      for (final (from, to) in [
        ('"l":3900', '"l":3901'),
        ('"a":12', '"a":13'),
        ('"b":40', '"b":41'),
        ('"share":900', '"share":901'),
        (',{"l":3900,"a":12,"b":40,"share":900}', ''),
        ('"edge":643', '"edge":644'),
        ('"strong":173', '"strong":174'),
        ('"frag":78', '"frag":79'),
        ('"aspect":158', '"aspect":159'),
        ('"twoRun":5461', '"twoRun":5462'),
        ('"legs":4755', '"legs":4756'),
        ('"srgb"', '"p3"'),
      ]) {
        final changed = converter.fromSql(json.replaceFirst(from, to));
        expect(changed, isNotNull, reason: to);
        expect(changed, isNot(analysis), reason: to);
      }
    });

    test('malformed JSON reads as not analyzed', () {
      for (final bad in [
        '',
        '{',
        'null',
        '[]',
        '{}',
        json.replaceFirst(',"legs":4755', ''),
        json.replaceFirst('"edge":643', '"edge":643.5'),
        json.replaceFirst('"edge":643', '"edge":"643"'),
        json.replaceFirst('"srgb"', '"adobe"'),
        json.replaceFirst('"share":900', '"shares":900'),
        json.replaceFirst('"share":900', '"share":0'),
        json.replaceFirst('"l":3900', '"l":-1'),
      ]) {
        expect(converter.fromSql(bad), isNull, reason: bad);
      }
    });

    test('the nullable column round-trips through the database', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final items = [
        testItem('polo', .top, type: .polo, analysis: analysis),
        testItem('odd', .bottom, type: .polo),
        testItem('plain', .shoes),
      ];
      await FakeWardrobeRepository(db).seed(items);
      Future<Map<String, Object?>> read() async => {
        for (final item in await db.select(db.clothingItems).get())
          item.id: (item.type, item.analysis, item.analysisVersion),
      };

      expect(await db.select(db.clothingItems).get(), unorderedEquals(items));
      expect(await read(), {
        'polo': (GarmentType.polo, analysis, analysisVersion),
        'odd': (null, null, null),
        'plain': (null, null, null),
      });
      final raw = await db
          .customSelect(
            "SELECT type_code, analysis FROM clothing_items WHERE id = 'polo'",
          )
          .getSingle();
      expect(raw.data, {'type_code': 'polo', 'analysis': json});

      await db.customStatement(
        "UPDATE clothing_items SET analysis = '{' WHERE id = 'polo'",
      );
      expect((await read())['polo'], (GarmentType.polo, null, analysisVersion));
    });
  });
}
