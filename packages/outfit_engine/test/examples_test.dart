import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

// The customer's examples (step 005).
final suitJacket = piece('suit-jacket', .suitJacket, .charcoal);
final dressShirt = piece('dress-shirt', .dressShirt, .white);
final suitTrousers = piece('suit-trousers', .suitTrousers, .charcoal);
final dressShoes = piece('dress-shoes', .dressShoes, .black);
final polo = piece('polo', .polo, .navy);
final khakis = piece('khakis', .chinos, .khaki);
final loafers = piece('loafers', .loafers, .brown);
final sweatshirt = piece('sweatshirt', .sweatshirt, .gray);
final jeans = piece('jeans', .jeans, .denim);
final sneakers = piece('sneakers', .sneakers, .white);

final suit = [suitJacket, dressShirt, suitTrousers, dressShoes];
final poloOutfit = [polo, khakis, loafers];
final sweatshirtOutfit = [sweatshirt, jeans, sneakers];

OutfitIdea first(List<WardrobePiece> wardrobe, Occasion occasion) =>
    OutfitRanking(wardrobe, occasion).ideas.first;

List<String> ids(List<WardrobePiece> outfit) =>
    (outfit.toList()..sort(WardrobePiece.compareBodyOrder))
        .map((piece) => piece.id)
        .toList();

void main() {
  test('bad: a dress shirt with athletic shorts is poor and ranks last', () {
    final ideas = OutfitRanking([
      dressShirt,
      piece('shorts', .sportsShorts, .black),
      khakis,
    ], .everyday).ideas;
    expect(
      [for (final idea in ideas) idea.ids],
      [
        ['dress-shirt', 'khakis'],
        ['dress-shirt', 'shorts'],
      ],
    );
    expect([for (final idea in ideas) idea.poor], [false, true]);
    expect(
      lines(ideas.last),
      contains(
        '-10 formality.clash: '
        'The white dress shirt is far dressier than the black sports shorts.',
      ),
    );
  });

  test('bad: a bright red shirt with pink pants is poor and ranks last', () {
    final ideas = OutfitRanking([
      piece('shirt', .casualShirt, .red),
      piece('pink', .chinos, .pink),
      khakis,
    ], .everyday).ideas;
    expect(
      [for (final idea in ideas) idea.ids],
      [
        ['shirt', 'khakis'],
        ['shirt', 'pink'],
      ],
    );
    expect([for (final idea in ideas) idea.poor], [false, true]);
    expect(
      lines(ideas.last),
      contains(
        '-10 color.clash: '
        'The red casual shirt clashes with the pink chinos or khakis.',
      ),
    );
  });

  test('good: a suit, with its jacket because the jacket helps', () {
    final interview = first(suit, .jobInterview);
    expect(interview.ids, ids(suit));
    expect(lines(interview), [
      '+4 formality.shared: Everything is business.',
      '+8 suit.matched: A matching suit.',
      '+4 color.count: All neutrals.',
      '+2 color.contrast: The top and bottoms contrast.',
      '+6 occasion.fit: Right for the occasion.',
    ]);
    expect(interview.score, 24);

    final everyday = first(suit, .everyday);
    expect(everyday.ids, ids(suit));
    expect(everyday.score, 12);
    expect(
      lines(everyday),
      contains(
        '-6 occasion.stretch: '
        'The charcoal suit jacket is a stretch for the occasion.',
      ),
    );

    final noJacket = suit.where((piece) => piece != suitJacket).toList();
    expect(first(noJacket, .jobInterview).score, 16);
    expect(first(noJacket, .everyday).score, 4);
  });

  test('good: a polo with khakis', () {
    for (final occasion in [Occasion.everyday, Occasion.jobInterview]) {
      final idea = first(poloOutfit, occasion);
      expect(idea.ids, ids(poloOutfit));
      expect(lines(idea), [
        '+4 formality.shared: Everything is smart casual.',
        '+4 color.count: All neutrals.',
        '+1 color.contrast: The top and bottoms contrast.',
        '+6 occasion.fit: Right for the occasion.',
      ]);
      expect(idea.score, 15);
    }
  });

  test('good: a grey sweatshirt with jeans, but not for a job interview', () {
    final everyday = first(sweatshirtOutfit, .everyday);
    expect(everyday.ids, ids(sweatshirtOutfit));
    expect(lines(everyday), [
      '+4 formality.shared: Everything is casual.',
      '+4 color.count: All neutrals.',
      '+6 occasion.fit: Right for the occasion.',
    ]);
    expect(everyday.score, 14);

    final interview = first(sweatshirtOutfit, .jobInterview);
    expect(interview.poor, isTrue);
    expect(
      lines(interview),
      contains(
        "-10 occasion.off: The gray sweatshirt or hoodie doesn't suit the "
        'occasion.',
      ),
    );
  });

  group('all ten good pieces in one wardrobe', () {
    final wardrobe = [...suit, ...poloOutfit, ...sweatshirtOutfit];
    int scoreOf(List<WardrobePiece> outfit, Occasion occasion) => OutfitRanking(
      wardrobe,
      occasion,
    ).ideas.singleWhere((idea) => '${idea.ids}' == '${ids(outfit)}').score;

    test('a job interview starts with the suit', () {
      final idea = first(wardrobe, .jobInterview);
      expect(idea.ids, ids(suit));
      expect(idea.score, 24);
      final withLoafers = [suitJacket, dressShirt, suitTrousers, loafers];
      expect(scoreOf(withLoafers, .jobInterview), 24);
    });

    test('everyday puts the polo and the sweatshirt above the suit', () {
      expect(scoreOf(poloOutfit, .everyday), 15);
      expect(scoreOf(sweatshirtOutfit, .everyday), 14);
      expect(scoreOf(suit, .everyday), 12);
    });
  });

  group('color stance', () {
    List<Contribution> fired(String rule, List<WardrobePiece> outfit) => [
      for (final contribution in score(outfit).contributions)
        if (contribution.rule == rule) contribution,
    ];

    test('all neutrals score as well as one color with neutrals', () {
      final neutral = fired('color.count', [
        piece('tee', .tShirt, .white),
        jeans,
      ]);
      final oneColor = fired('color.count', [
        piece('tee', .tShirt, .red),
        jeans,
      ]);
      expect(
        [
          for (final c in [...neutral, ...oneColor]) c.points,
        ],
        [4, 4],
      );
    });

    test('each pair of brights from different families costs 6', () {
      final brights = fired('color.brights', [
        piece('tee', .tShirt, .red),
        piece('chinos', .chinos, .green),
        piece('sneakers', .sneakers, .blue),
      ]);
      expect([for (final c in brights) c.points], [-6, -6, -6]);
    });

    test('red with pink is poor on main pieces and costs 8 elsewhere', () {
      for (final pink in [PaletteColor.pink, PaletteColor.hotPink]) {
        final tee = piece('tee', .tShirt, .red);
        expect(score([tee, piece('chinos', .chinos, pink)]).poor, isTrue);
        final shoes = score([tee, jeans, piece('sneakers', .sneakers, pink)]);
        expect(shoes.poor, isFalse);
        expect(
          [for (final c in fired('color.clashMinor', shoes.pieces)) c.points],
          [-8],
        );
      }
    });
  });
}
