import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

final whiteTee = piece('white-tee', .tShirt, .white);
final jeans = piece('jeans', .jeans, .denim);
final sneakers = piece('sneakers', .sneakers, .white);
final dressShirt = piece('dress-shirt', .dressShirt, .white);
final suitTrousers = piece('suit-trousers', .suitTrousers, .charcoal);
final dressShoes = piece('dress-shoes', .dressShoes, .black);

List<OutfitIdea> rank(
  List<WardrobePiece> pieces, [
  Occasion occasion = .everyday,
]) => OutfitRanking(pieces, occasion).ideas;

List<List<String>> idsOf(Iterable<OutfitIdea> ideas) => [
  for (final idea in ideas) idea.ids,
];

final fixtureIdeas = [
  for (final pieces in [menswear, womenswear, mixed])
    for (final occasion in Occasion.values) rank(pieces, occasion),
];

void main() {
  test('poor ideas come after every acceptable one', () {
    for (final ideas in fixtureIdeas) {
      expect(
        [for (final idea in ideas) idea.poor].skipWhile((poor) => !poor),
        everyElement(isTrue),
      );
    }
    expect(rank(mixed).last.poor, isTrue);
  });

  test('every idea wears shoes when some are owned, and one accessory at '
      'most', () {
    for (final idea in fixtureIdeas.expand((ideas) => ideas)) {
      expect(idea.pieces.where((p) => p.category == .shoes), hasLength(1));
      expect(
        idea.pieces.where((p) => p.category == .accessory).length,
        lessThan(2),
      );
      expect(
        idea.contributions.fold(0, (sum, c) => sum + c.points),
        idea.score,
      );
    }
    expect(idsOf(rank([whiteTee, jeans])), [
      ['white-tee', 'jeans'],
    ]);
  });

  test('outerwear and accessories go in only when they raise the score', () {
    expect(
      rank([
        piece('suit-jacket', .suitJacket, .charcoal),
        dressShirt,
        suitTrousers,
        dressShoes,
      ], .jobInterview).first.ids,
      ['suit-jacket', 'dress-shirt', 'suit-trousers', 'dress-shoes'],
    );
    expect(idsOf(rank([whiteTee, jeans, sneakers, piece('bag', .bag, .tan)])), [
      ['white-tee', 'jeans', 'sneakers'],
    ]);
    // The puffer echoes the shirt's navy, but it's far too warm for shorts.
    final ideas = rank([
      piece('puffer', .puffer, .navy),
      piece('print-tee', .tShirt, .white, .navy),
      piece('chinos', .chinos, .khaki),
      piece('shorts', .shorts, .khaki),
      sneakers,
    ]);
    expect(idsOf(ideas.where((idea) => idea.ids.contains('puffer'))), [
      ['puffer', 'print-tee', 'chinos', 'sneakers'],
    ]);
  });

  test('shoes and optional pieces are picked by their points, not their '
      'ids', () {
    expect(
      rank([
        piece('a-boots', .boots, .black),
        piece('b-loafers', .loafers, .black),
        piece('c-dress-shoes', .dressShoes, .black),
        dressShirt,
        suitTrousers,
      ], .jobInterview).first.ids,
      ['dress-shirt', 'suit-trousers', 'c-dress-shoes'],
    );
    expect(
      rank([
        piece('a-boots', .boots, .black),
        piece('b-heels', .heels, .black),
        piece('blouse', .blouse, .cream),
        piece('trousers', .dressTrousers, .black),
      ], .jobInterview).first.ids,
      ['blouse', 'trousers', 'b-heels'],
    );
    expect(
      rank([
        piece('a-blazer', .blazer, .navy),
        piece('b-cardigan', .cardigan, .gray),
        piece('c-light-jacket', .lightJacket, .olive),
        piece('d-rain-jacket', .rainJacket, .black),
        whiteTee,
        jeans,
        sneakers,
      ], .rainyDay).first.ids,
      ['d-rain-jacket', 'white-tee', 'jeans', 'sneakers'],
    );
    expect(
      rank([
        piece('a-bag', .bag, .black),
        piece('b-scarf', .scarf, .gray),
        piece('c-watch', .jewelry, .lightGray),
        piece('d-tie', .tie, .burgundy),
        dressShirt,
        suitTrousers,
        dressShoes,
      ], .jobInterview).first.ids,
      ['dress-shirt', 'suit-trousers', 'dress-shoes', 'd-tie'],
    );
  });

  test('each top and bottoms keep their best two outfits', () {
    expect(
      rank([
        whiteTee,
        jeans,
        sneakers,
        piece('boots', .boots, .brown),
        piece('loafers', .loafers, .brown),
      ]),
      hasLength(2),
    );
  });

  test('a top or bottoms look seen in the last three ideas costs 3 '
      'points', () {
    final close = rank([
      piece('tee-white', .tShirt, .white),
      piece('tee-gray', .tShirt, .gray),
      piece('tee-charcoal', .tShirt, .charcoal),
      piece('chinos-black', .chinos, .black),
      piece('chinos-charcoal', .chinos, .charcoal),
      piece('chinos-navy', .chinos, .navy),
    ]);
    expect(idsOf(close.take(3)), [
      ['tee-white', 'chinos-black'],
      ['tee-gray', 'chinos-charcoal'],
      ['tee-charcoal', 'chinos-navy'],
    ]);
    // With navy bottoms the shirt scores 4 more than the tee, so it returns.
    final apart = rank([
      piece('shirt', .casualShirt, .lightBlue),
      piece('tee', .tShirt, .gray),
      piece('chinos-charcoal', .chinos, .charcoal),
      piece('chinos-navy', .chinos, .navy),
      piece('jeans-navy', .jeans, .navy),
    ]);
    expect(idsOf(apart.take(2)), [
      ['shirt', 'chinos-navy'],
      ['shirt', 'jeans-navy'],
    ]);
  });

  test('the fixtures start Rainy Day with a waterproof layer, and only a job '
      'interview with the suit', () {
    for (final pieces in [menswear, womenswear, mixed]) {
      expect(
        rank(pieces, .rainyDay).first.pieces.where(
          (p) => p.type.facts.contains(GarmentFact.waterproof),
        ),
        hasLength(1),
      );
    }
    for (final occasion in Occasion.values) {
      expect(
        rank(menswear, occasion).first.ids.contains('suit-jacket-charcoal'),
        occasion == Occasion.jobInterview,
      );
    }
  });

  test('a suit jacket goes only over a dress shirt or blouse', () {
    final patterned = [
      piece('check-jacket', .suitJacket, .navy, .white),
      piece('oxford', .casualShirt, .white),
      piece('trousers', .suitTrousers, .navy),
      piece('loafers', .loafers, .brown),
    ];
    for (final idea in [
      ...fixtureIdeas.expand((ideas) => ideas),
      for (final occasion in Occasion.values) ...rank(patterned, occasion),
    ]) {
      if (idea.pieces.any((p) => p.type == .suitJacket)) {
        expect(
          idea.pieces.where((p) => p.type == .dressShirt || p.type == .blouse),
          hasLength(1),
        );
      }
    }
  });

  test('a job interview prefers a dress shirt to a polo or casual shirt, and '
      'khakis to jeans', () {
    expect(
      rank([
        piece('blazer', .blazer, .navy),
        piece('polo', .polo, .lightBlue),
        piece('oxford', .casualShirt, .lightBlue),
        dressShirt,
        piece('khakis', .chinos, .khaki),
        piece('loafers', .loafers, .brown),
      ], .jobInterview).first.ids,
      ['dress-shirt', 'khakis', 'loafers'],
    );
    expect(
      rank([
        piece('oxford', .casualShirt, .lightBlue),
        dressShirt,
        piece('jeans', .jeans, .denim),
      ], .jobInterview).first.ids,
      ['dress-shirt', 'jeans'],
    );
    expect(
      rank([
        piece('polo', .polo, .navy),
        piece('jeans', .jeans, .denim),
        piece('khakis', .chinos, .khaki),
      ], .jobInterview).first.ids,
      ['polo', 'khakis'],
    );
    final inSneakers = rank([
      dressShirt,
      piece('polo', .polo, .navy),
      piece('khakis', .chinos, .khaki),
      piece('jeans', .jeans, .denim),
      piece('sneakers', .sneakers, .white),
    ], .jobInterview);
    expect(inSneakers.first.ids, ['dress-shirt', 'khakis', 'sneakers']);
    expect(inSneakers.first.score, greaterThan(inSneakers[1].score));
  });

  test('a job interview puts neutral bottoms before colorful ones', () {
    expect(
      idsOf(
        rank([
          piece('polo', .polo, .navy),
          piece('pink-chinos', .chinos, .pink),
          piece('khakis', .chinos, .khaki),
        ], .jobInterview),
      ),
      [
        ['polo', 'khakis'],
        ['polo', 'pink-chinos'],
      ],
    );
  });

  test('ideaAt wraps around, and no top with bottoms or dress gives no '
      'ideas', () {
    final ranking = OutfitRanking(menswear, .everyday);
    expect(ranking.ideaAt(ranking.ideas.length + 1), same(ranking.ideas[1]));
    expect(OutfitRanking([], .everyday).ideaAt(0), isNull);
    expect(rank([whiteTee, sneakers]), isEmpty);
  });

  test('the same pieces in any order give the same ideas', () {
    List<List<String>> run(List<WardrobePiece> pieces, Occasion occasion) => [
      for (final idea in rank(pieces, occasion)) ['$idea', ...lines(idea)],
    ];
    for (final pieces in [
      menswear,
      womenswear,
      mixed,
      generatedWardrobe(200),
    ]) {
      final n = pieces.length;
      for (final occasion in Occasion.values) {
        final expected = run(pieces, occasion);
        for (final order in [
          pieces,
          pieces.reversed.toList(),
          [...pieces.skip(n ~/ 3), ...pieces.take(n ~/ 3)],
          [
            for (var i = 0; i < n; i += 2) pieces[i],
            for (var i = 1; i < n; i += 2) pieces[i],
          ],
        ]) {
          expect(run(order, occasion), expected);
        }
      }
    }
  });

  test('a repeated id throws', () {
    expect(
      () => rank([whiteTee, piece('white-tee', .polo, .navy), jeans]),
      throwsArgumentError,
    );
  });

  test('1,000 pieces rank in well under a second', () {
    final pieces = generatedWardrobe(1000);
    rank(pieces);
    final watch = Stopwatch()..start();
    expect(rank(pieces), isNotEmpty);
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });
}
