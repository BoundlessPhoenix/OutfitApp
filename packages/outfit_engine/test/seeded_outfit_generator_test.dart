import 'dart:math' as math;

import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

const top = ClothingCategory.top;
const bottom = ClothingCategory.bottom;
const dress = ClothingCategory.dress;
const outerwear = ClothingCategory.outerwear;
const shoes = ClothingCategory.shoes;
const accessory = ClothingCategory.accessory;

List<OutfitIdea?> firstIdeas(OutfitGenerator generator, int count) => [
  for (var i = 0; i < count; i++) generator.ideaAt(i),
];

void expectValid(OutfitIdea idea, List<WardrobePiece> wardrobe) {
  final categories = [for (final p in idea.pieces) p.category];
  expect(categories.toSet(), hasLength(categories.length), reason: '$idea');
  final isOnePiece = categories.contains(dress);
  expect(
    isOnePiece
        ? !categories.contains(top) && !categories.contains(bottom)
        : categories.contains(top) && categories.contains(bottom),
    isTrue,
    reason: 'top + bottom or a dress: $idea',
  );
  expect(
    categories.contains(shoes),
    wardrobe.any((p) => p.category == shoes),
    reason: 'shoes whenever owned: $idea',
  );
  expect(wardrobe, containsAll(idea.pieces));
  expect(
    idea.pieces,
    orderedEquals(idea.pieces.toList()..sort(WardrobePiece.compareBodyOrder)),
  );
}

void main() {
  group('determinism', () {
    test('the same wardrobe and seed give the same sequence', () {
      final a = SeededOutfitGenerator(capsuleWardrobe, seed: 7);
      final b = SeededOutfitGenerator(capsuleWardrobe, seed: 7);
      expect(firstIdeas(a, 300), firstIdeas(b, 300));
    });

    test('ideaAt(n) does not depend on which indices were asked first', () {
      final sequential = firstIdeas(
        SeededOutfitGenerator(capsuleWardrobe, seed: 7),
        200,
      );
      final jumping = SeededOutfitGenerator(capsuleWardrobe, seed: 7);
      expect(jumping.ideaAt(199), sequential[199]);
      expect(jumping.ideaAt(42), sequential[42]);
      expect(jumping.ideaAt(0), sequential[0]);
    });

    test('shuffled input order gives the same sequence', () {
      final expected = firstIdeas(
        SeededOutfitGenerator(capsuleWardrobe, seed: 7),
        200,
      );
      final orders = [
        capsuleWardrobe.reversed.toList(),
        for (var s = 0; s < 10; s++)
          capsuleWardrobe.toList()..shuffle(math.Random(s)),
      ];
      for (final order in orders) {
        expect(
          firstIdeas(SeededOutfitGenerator(order, seed: 7), 200),
          expected,
        );
      }
    });

    test('different seeds give different sequences', () {
      expect(
        firstIdeas(SeededOutfitGenerator(capsuleWardrobe, seed: 1), 20),
        isNot(firstIdeas(SeededOutfitGenerator(capsuleWardrobe, seed: 2), 20)),
      );
    });

    test('only the low 32 bits of the seed are used', () {
      final masked = SeededOutfitGenerator(capsuleWardrobe, seed: -1);
      expect(masked.seed, 0xFFFFFFFF);
      expect(
        firstIdeas(masked, 50),
        firstIdeas(
          SeededOutfitGenerator(capsuleWardrobe, seed: 0xFFFFFFFF),
          50,
        ),
      );
    });
  });

  group('validity', () {
    for (final (name, wardrobe) in [
      ('capsule', capsuleWardrobe),
      ('dress-only', dressWardrobe),
    ]) {
      test('every idea is a valid outfit ($name wardrobe)', () {
        for (var seed = 0; seed < 50; seed++) {
          final generator = SeededOutfitGenerator(wardrobe, seed: seed);
          for (final idea in firstIdeas(generator, 50)) {
            expectValid(idea!, wardrobe);
          }
        }
      });
    }

    test('a top without any bottoms is never picked', () {
      final generator = SeededOutfitGenerator(dressWardrobe, seed: 3);
      for (final idea in firstIdeas(generator, 200)) {
        expect(idea!.ids, isNot(contains('top-cami')));
      }
    });

    test('outerwear and accessories appear in some ideas, not all', () {
      final ideas = firstIdeas(
        SeededOutfitGenerator(capsuleWardrobe, seed: 11),
        100,
      );
      for (final category in [outerwear, accessory]) {
        final withIt = ideas.where(
          (idea) => idea!.pieces.any((p) => p.category == category),
        );
        expect(withIt, isNotEmpty, reason: '$category');
        expect(withIt.length, lessThan(ideas.length), reason: '$category');
      }
    });

    test('every piece shows up eventually', () {
      final seen = {
        for (final idea in firstIdeas(
          SeededOutfitGenerator(capsuleWardrobe, seed: 5),
          500,
        ))
          ...idea!.pieces,
      };
      expect(seen, unorderedEquals(capsuleWardrobe));
    });
  });

  group('no back-to-back repeats', () {
    // Each has exactly two outfits, so repeats exhaust all redraws often.
    final twoOutfitWardrobes = {
      'outerwear toggles': [
        piece('t', top),
        piece('b', bottom),
        piece('o', outerwear),
      ],
      'accessory toggles': [
        piece('d', dress),
        piece('a', accessory),
        piece('s', shoes),
      ],
      'two shoes': [
        piece('t', top),
        piece('b', bottom),
        ...pieces(shoes, ['s1', 's2']),
      ],
      'two dresses': pieces(dress, ['d1', 'd2']),
      'top or dress': [piece('t', top), piece('b', bottom), piece('d', dress)],
      'two bottoms': [
        piece('t', top),
        ...pieces(bottom, ['b1', 'b2']),
      ],
    };
    for (final MapEntry(key: name, value: wardrobe)
        in twoOutfitWardrobes.entries) {
      test(name, () {
        for (var seed = 0; seed < 3; seed++) {
          final ideas = firstIdeas(
            SeededOutfitGenerator(wardrobe, seed: seed),
            3000,
          );
          for (var i = 1; i < ideas.length; i++) {
            expect(ideas[i], isNot(ideas[i - 1]), reason: 'index $i');
            expectValid(ideas[i]!, wardrobe);
          }
        }
      });
    }

    test('the capsule wardrobe never repeats back to back', () {
      final ideas = firstIdeas(
        SeededOutfitGenerator(capsuleWardrobe, seed: 9),
        2000,
      );
      for (var i = 1; i < ideas.length; i++) {
        expect(ideas[i], isNot(ideas[i - 1]), reason: 'index $i');
      }
    });

    test('a single possible outfit repeats', () {
      final wardrobe = [piece('t', top), piece('b', bottom), piece('s', shoes)];
      final ideas = firstIdeas(SeededOutfitGenerator(wardrobe, seed: 1), 10);
      expect(ideas.toSet(), {OutfitIdea(wardrobe)});
    });
  });

  group('no possible outfit', () {
    final wardrobes = {
      'empty': <WardrobePiece>[],
      'tops only': pieces(top, ['t1', 't2']),
      'bottoms only': pieces(bottom, ['b1']),
      'everything but a base': [
        piece('t', top),
        piece('o', outerwear),
        piece('s', shoes),
        piece('a', accessory),
      ],
    };
    for (final MapEntry(key: name, value: wardrobe) in wardrobes.entries) {
      test('$name gives null', () {
        final generator = SeededOutfitGenerator(wardrobe, seed: 1);
        expect(generator.ideaAt(0), isNull);
        expect(generator.ideaAt(25), isNull);
      });
    }
  });

  group('input checks', () {
    test('a negative index throws', () {
      expect(
        () => SeededOutfitGenerator(capsuleWardrobe, seed: 1).ideaAt(-1),
        throwsRangeError,
      );
    });

    test('exact duplicate pieces are ignored', () {
      final doubled = [...capsuleWardrobe, ...capsuleWardrobe.take(4)];
      expect(
        firstIdeas(SeededOutfitGenerator(doubled, seed: 4), 100),
        firstIdeas(SeededOutfitGenerator(capsuleWardrobe, seed: 4), 100),
      );
    });

    test('one id in two categories throws', () {
      expect(
        () => SeededOutfitGenerator([
          piece('x', top),
          piece('x', dress),
        ], seed: 1),
        throwsArgumentError,
      );
    });
  });

  group('OutfitIdea', () {
    test('keeps pieces in body order', () {
      final idea = OutfitIdea([
        piece('s', shoes),
        piece('b', bottom),
        piece('o', outerwear),
        piece('t', top),
      ]);
      expect(idea.ids, ['o', 't', 'b', 's']);
      expect(
        () => idea.pieces.add(piece('a', accessory)),
        throwsUnsupportedError,
      );
    });

    test('compares by ids', () {
      final a = OutfitIdea([piece('t', top), piece('b', bottom)]);
      final b = OutfitIdea([piece('b', bottom), piece('t', top)]);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(OutfitIdea([piece('t', top), piece('b2', bottom)])));
      expect(a, isNot(OutfitIdea([piece('t', top)])));
    });
  });

  test('a large wardrobe stays fast', () {
    final wardrobe = [
      for (final category in ClothingCategory.values)
        for (var i = 0; i < 500; i++) piece('${category.name}-$i', category),
    ];
    final clock = Stopwatch()..start();
    final generator = SeededOutfitGenerator(wardrobe, seed: 1);
    generator.ideaAt(9999);
    clock.stop();
    expect(clock.elapsedMilliseconds, lessThan(500));
  });
}
