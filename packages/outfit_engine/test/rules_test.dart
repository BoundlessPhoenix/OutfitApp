import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

import 'support/fixture_wardrobes.dart';

final whiteTee = piece('white-tee', .tShirt, .white);
final redTee = piece('red-tee', .tShirt, .red);
final jeans = piece('jeans', .jeans, .denim);
final redJeans = piece('red-jeans', .jeans, .red);
final khakis = piece('khakis', .chinos, .khaki);
final sageChinos = piece('sage-chinos', .chinos, .sage);
final navyChinos = piece('navy-chinos', .chinos, .navy);
final polo = piece('polo', .polo, .navy);
final dressShirt = piece('dress-shirt', .dressShirt, .white);
final printShirt = piece('print-shirt', .casualShirt, .white, .navy);
final suitJacket = piece('suit-jacket', .suitJacket, .charcoal);
final suitTrousers = piece('suit-trousers', .suitTrousers, .charcoal);
final sportsShorts = piece('sports-shorts', .sportsShorts, .black);
final denimJacket = piece('denim-jacket', .denimJacket, .denim);
final loafers = piece('loafers', .loafers, .brown);

const poorRules = {
  'formality.clash',
  'warmth.clash',
  'color.clash',
  'occasion.off',
};

/// Per rule id: an outfit and occasion, and that rule's firings.
final rows = <(String, List<WardrobePiece>, Occasion, List<String>)>[
  (
    'formality.clash',
    [dressShirt, sportsShorts],
    .everyday,
    [
      '-10 formality.clash: '
          'The white dress shirt is far dressier than the black sports shorts.',
    ],
  ),
  (
    'warmth.clash',
    [
      piece('puffer', .puffer, .black),
      whiteTee,
      piece('shorts', .shorts, .khaki),
    ],
    .everyday,
    [
      '-10 warmth.clash: '
          'The black puffer is for much colder weather than the khaki shorts.',
    ],
  ),
  (
    'color.clash',
    [
      piece('red-shirt', .casualShirt, .red),
      piece('pink-chinos', .chinos, .pink),
    ],
    .everyday,
    [
      '-10 color.clash: '
          'The red casual shirt clashes with the pink chinos or khakis.',
    ],
  ),
  (
    'color.clash',
    [piece('hot-pink-tank', .tankTop, .hotPink), redJeans],
    .everyday,
    ['-10 color.clash: The hot pink tank top clashes with the red jeans.'],
  ),
  (
    'occasion.off',
    [piece('hoodie', .sweatshirt, .gray), jeans],
    .jobInterview,
    [
      '-10 occasion.off: '
          "The gray sweatshirt or hoodie doesn't suit the occasion.",
    ],
  ),
  (
    'occasion.off',
    [dressShirt, sportsShorts],
    .jobInterview,
    ["-10 occasion.off: The black sports shorts don't suit the occasion."],
  ),
  (
    'formality.shared',
    [polo, khakis, loafers],
    .everyday,
    ['+4 formality.shared: Everything is smart casual.'],
  ),
  (
    'formality.stretch',
    [
      piece('sports-top', .sportsTop, .black),
      piece('navy-jeans', .jeans, .navy),
    ],
    .everyday,
    [
      '-4 formality.stretch: '
          'The navy jeans are dressier than the black sports top.',
    ],
  ),
  (
    'formality.stretch',
    [piece('other-top', .otherTop), suitTrousers],
    .everyday,
    [
      '-4 formality.stretch: '
          'The charcoal suit trousers are dressier than the top.',
    ],
  ),
  (
    'warmth.stretch',
    [piece('sweater', .sweater, .gray), piece('shorts', .shorts, .khaki)],
    .everyday,
    [
      '-3 warmth.stretch: '
          'The gray sweater is for colder weather than the khaki shorts.',
    ],
  ),
  (
    'suit.matched',
    [suitJacket, dressShirt, suitTrousers],
    .jobInterview,
    ['+8 suit.matched: A matching suit.'],
  ),
  (
    'suit.mismatched',
    [piece('navy-suit-jacket', .suitJacket, .navy), dressShirt, suitTrousers],
    .jobInterview,
    ["-6 suit.mismatched: The suit pieces don't match."],
  ),
  (
    'suit.orphan',
    [
      suitJacket,
      dressShirt,
      piece('dress-trousers', .dressTrousers, .charcoal),
    ],
    .jobInterview,
    ['-4 suit.orphan: The suit jacket needs its trousers.'],
  ),
  (
    'tie.completes',
    [dressShirt, suitTrousers, piece('tie', .tie, .burgundy)],
    .jobInterview,
    ['+3 tie.completes: The tie finishes the look.'],
  ),
  (
    'color.count',
    [whiteTee, jeans],
    .everyday,
    ['+4 color.count: All neutrals.'],
  ),
  (
    'color.count',
    [redTee, jeans],
    .everyday,
    ['+4 color.count: One color with neutrals.'],
  ),
  (
    'color.count',
    [piece('red-print-shirt', .casualShirt, .white, .red), jeans],
    .everyday,
    ['+4 color.count: One color with neutrals.'],
  ),
  ('color.count', [redTee, sageChinos], .everyday, []),
  (
    'color.count',
    [redTee, sageChinos, piece('lavender-sneakers', .sneakers, .lavender)],
    .everyday,
    ['-5 color.count: Too many colors.'],
  ),
  (
    'color.count',
    [
      redTee,
      sageChinos,
      piece('lavender-sneakers', .sneakers, .lavender),
      piece('yellow-bag', .bag, .yellow),
    ],
    .everyday,
    ['-10 color.count: Far too many colors.'],
  ),
  (
    'color.count',
    [
      piece('unmeasured-tee', .tShirt),
      piece('unmeasured-jeans', .jeans),
      piece('red-sneakers', .sneakers, .red),
    ],
    .everyday,
    [],
  ),
  (
    'color.clashMinor',
    [redTee, jeans, piece('pink-sneakers', .sneakers, .pink)],
    .everyday,
    [
      '-8 color.clashMinor: '
          'The red t-shirt clashes with the pink sneakers.',
    ],
  ),
  (
    'color.clashMinor',
    [whiteTee, redJeans, piece('hot-pink-sneakers', .sneakers, .hotPink)],
    .everyday,
    ['-8 color.clashMinor: The red jeans clash with the hot pink sneakers.'],
  ),
  (
    'color.brights',
    [
      redTee,
      piece('green-chinos', .chinos, .green),
      piece('blue-sneakers', .sneakers, .blue),
    ],
    .everyday,
    [
      '-6 color.brights: '
          'The red t-shirt and the green chinos or khakis compete.',
      '-6 color.brights: The red t-shirt and the blue sneakers compete.',
      '-6 color.brights: '
          'The green chinos or khakis and the blue sneakers compete.',
    ],
  ),
  (
    'color.nearMiss',
    [whiteTee, piece('cream-chinos', .chinos, .cream)],
    .everyday,
    [
      '-2 color.nearMiss: The white t-shirt and the cream chinos or khakis '
          'are almost the same white.',
    ],
  ),
  (
    'color.tonal',
    [piece('light-blue-shirt', .casualShirt, .lightBlue), navyChinos],
    .everyday,
    ['+3 color.tonal: Tonal blues.'],
  ),
  (
    'color.contrast',
    [polo, khakis],
    .everyday,
    ['+1 color.contrast: The top and bottoms contrast.'],
  ),
  (
    'color.contrast',
    [dressShirt, suitTrousers],
    .everyday,
    ['+2 color.contrast: The top and bottoms contrast.'],
  ),
  (
    'color.echo',
    [printShirt, navyChinos],
    .everyday,
    [
      '+2 color.echo: '
          'The white casual shirt picks up the navy chinos or khakis.',
    ],
  ),
  (
    'pattern.one',
    [printShirt, khakis],
    .everyday,
    ['+1 pattern.one: One pattern, the rest solid.'],
  ),
  (
    'pattern.two',
    [printShirt, piece('print-skirt', .kneeLengthSkirt, .navy, .pink)],
    .everyday,
    ['-4 pattern.two: Two patterns compete.'],
  ),
  (
    'denim.sameWash',
    [denimJacket, whiteTee, jeans],
    .everyday,
    ['-3 denim.sameWash: The denim washes are too alike.'],
  ),
  (
    'leather.match',
    [whiteTee, khakis, loafers, piece('brown-belt', .belt, .brown)],
    .everyday,
    ['+2 leather.match: The belt matches the shoes.'],
  ),
  (
    'leather.clash',
    [whiteTee, khakis, loafers, piece('black-belt', .belt, .black)],
    .everyday,
    ["-4 leather.clash: The belt and shoes don't match."],
  ),
  (
    'length.cropBalance',
    [piece('crop-top', .cropTop, .pink), jeans],
    .everyday,
    ['+2 length.cropBalance: The cropped top balances the denim jeans.'],
  ),
  (
    'length.shortOverLong',
    [denimJacket, piece('maxi-dress', .maxiDress, .pink)],
    .everyday,
    ['+2 length.shortOverLong: The short jacket balances the pink maxi dress.'],
  ),
  (
    'occasion.fit',
    [polo, khakis],
    .everyday,
    ['+6 occasion.fit: Right for the occasion.'],
  ),
  (
    'occasion.stretch',
    [suitJacket, dressShirt, suitTrousers],
    .everyday,
    [
      '-6 occasion.stretch: '
          'The charcoal suit jacket is a stretch for the occasion.',
    ],
  ),
  (
    'occasion.loud',
    [
      piece('red-dress-shirt', .dressShirt, .red),
      piece('blue-suit-trousers', .suitTrousers, .blue),
    ],
    .jobInterview,
    [
      '-3 occasion.loud: The red dress shirt is loud for the occasion.',
      '-3 occasion.loud: The blue suit trousers are loud for the occasion.',
    ],
  ),
  (
    'occasion.loud',
    [piece('print-dress-shirt', .dressShirt, .white, .navy), suitTrousers],
    .jobInterview,
    ['-3 occasion.loud: The white dress shirt is loud for the occasion.'],
  ),
  (
    'occasion.loud',
    [piece('red-dress-shirt', .dressShirt, .red), suitTrousers],
    .everyday,
    [],
  ),
  (
    'occasion.waterproof',
    [piece('rain-jacket', .rainJacket, .yellow), whiteTee, jeans],
    .rainyDay,
    ['+4 occasion.waterproof: The yellow rain jacket keeps the rain off.'],
  ),
  (
    'occasion.boots',
    [whiteTee, jeans, piece('boots', .boots, .brown)],
    .rainyDay,
    ['+2 occasion.boots: The brown boots suit wet streets.'],
  ),
  (
    'occasion.openShoes',
    [whiteTee, jeans, piece('sandals', .sandals, .tan)],
    .rainyDay,
    ['-6 occasion.openShoes: The tan sandals will get wet.'],
  ),
];

/// The ideas that wear both [a] and [b].
Iterable<OutfitIdea> wearing(
  List<OutfitIdea> ideas,
  WardrobePiece a,
  WardrobePiece b,
) => ideas.where((idea) => idea.ids.contains(a.id) && idea.ids.contains(b.id));

void main() {
  for (final (rule, outfit, occasion, expected) in rows) {
    test('$rule on ${[for (final p in outfit) p.id].join(' + ')} '
        'for ${occasion.label}', () {
      final idea = score(outfit, occasion);
      expect([
        for (final c in idea.contributions)
          if (c.rule == rule) '$c',
      ], expected);
      expect(idea.poor, poorRules.contains(rule));
    });
  }

  test('a tie goes only over a collared top', () {
    final blouse = piece('blouse', .blouse, .white);
    final tie = piece('tie', .tie, .burgundy);
    final ideas = OutfitRanking([
      blouse,
      dressShirt,
      suitTrousers,
      piece('shoes', .dressShoes, .black),
      tie,
    ], .jobInterview).ideas;
    expect(wearing(ideas, dressShirt, tie), isNotEmpty);
    expect(wearing(ideas, blouse, tie), isEmpty);
  });

  test('a belt goes only with a waist', () {
    final joggers = piece('joggers', .joggers, .gray);
    final belt = piece('belt', .belt, .brown);
    final ideas = OutfitRanking([
      whiteTee,
      jeans,
      joggers,
      piece('boots', .boots, .brown),
      belt,
    ], .everyday).ideas;
    expect(wearing(ideas, jeans, belt), isNotEmpty);
    expect(wearing(ideas, joggers, belt), isEmpty);
  });
}
