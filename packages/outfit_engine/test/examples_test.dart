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
        '-10 athletic.clash: '
        "The white dress shirt and the black sports shorts don't go together.",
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
      '+3 suit.matched: A matching suit.',
      '+4 color.count: All neutrals.',
      '+2 color.contrast: The top and bottoms contrast.',
      '+6 occasion.fit: Right for the occasion.',
      '+2 occasion.shoes: The black dress shoes suit the occasion.',
    ]);
    expect(interview.score, 21);

    final everyday = first(suit, .everyday);
    expect(everyday.ids, ids(suit));
    expect(everyday.score, 7);
    expect(
      lines(everyday),
      contains(
        '-6 occasion.stretch: '
        'The charcoal suit jacket is a stretch for the occasion.',
      ),
    );

    final noJacket = suit.where((piece) => piece != suitJacket).toList();
    expect(first(noJacket, .jobInterview).score, 18);
    expect(first(noJacket, .everyday).score, 4);
  });

  test('good: a polo with khakis, but a stretch for a job interview', () {
    final everyday = first(poloOutfit, .everyday);
    expect(everyday.ids, ids(poloOutfit));
    expect(lines(everyday), [
      '+4 formality.shared: Everything is smart casual.',
      '+4 color.count: All neutrals.',
      '+1 color.contrast: The top and bottoms contrast.',
      '+6 occasion.fit: Right for the occasion.',
    ]);
    expect(everyday.score, 15);

    final interview = first(poloOutfit, .jobInterview);
    expect(
      lines(interview),
      contains(
        '-6 occasion.stretch: The navy polo is a stretch for the occasion.',
      ),
    );
    expect(interview.score, 4);
  });

  test('good: a grey sweatshirt with jeans, but not for a job interview', () {
    final everyday = first(sweatshirtOutfit, .everyday);
    expect(everyday.ids, ids(sweatshirtOutfit));
    expect(lines(everyday), [
      '+4 formality.shared: Everything is casual.',
      '+4 color.count: All neutrals.',
      '+6 occasion.fit: Right for the occasion.',
      '+2 occasion.shoes: The white sneakers suit the occasion.',
    ]);
    expect(everyday.score, 16);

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

    test('a job interview starts with the suit and dress shoes', () {
      final idea = first(wardrobe, .jobInterview);
      expect(idea.ids, ids(suit));
      expect(idea.score, 21);
      final withLoafers = [suitJacket, dressShirt, suitTrousers, loafers];
      expect(scoreOf(withLoafers, .jobInterview), 20);
    });

    test('everyday puts the polo and the sweatshirt above the suit', () {
      expect(scoreOf(poloOutfit, .everyday), 15);
      expect(scoreOf(sweatshirtOutfit, .everyday), 16);
      expect(scoreOf(suit, .everyday), 7);
    });
  });
}
