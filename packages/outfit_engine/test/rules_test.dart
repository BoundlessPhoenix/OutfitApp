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
final blouse = piece('blouse', .blouse, .white);
final sportsTop = piece('sports-top', .sportsTop, .black);
final suitJacket = piece('suit-jacket', .suitJacket, .charcoal);
final suitTrousers = piece('suit-trousers', .suitTrousers, .charcoal);
final shorts = piece('shorts', .shorts, .khaki);
final sportsShorts = piece('sports-shorts', .sportsShorts, .black);
final joggers = piece('joggers', .joggers, .gray);
final denimJacket = piece('denim-jacket', .denimJacket, .denim);
final dressShoes = piece('dress-shoes', .dressShoes, .black);
final loafers = piece('loafers', .loafers, .brown);
final boots = piece('boots', .boots, .brown);

const poorRules = {
  'formality.clash',
  'warmth.clash',
  'color.clash',
  'athletic.clash',
  'occasion.off',
};

/// Per rule id: an outfit and occasion, and that rule's firings.
final rows = <(String, List<WardrobePiece>, Occasion, List<String>)>[
  (
    'formality.clash',
    [sportsTop, suitTrousers],
    .everyday,
    [
      '-10 formality.clash: '
          'The charcoal suit trousers are far dressier than the black sports top.',
    ],
  ),
  (
    'warmth.clash',
    [piece('puffer', .puffer, .black), whiteTee, shorts],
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
    'athletic.clash',
    [printShirt, sportsShorts],
    .everyday,
    [
      '-10 athletic.clash: '
          "The white casual shirt and the black sports shorts don't go together.",
    ],
  ),
  (
    'athletic.clash',
    [blouse, joggers],
    .everyday,
    [
      '-10 athletic.clash: '
          "The white blouse and the gray joggers don't go together.",
    ],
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
    'occasion.off',
    [dressShirt, shorts],
    .jobInterview,
    ["-10 occasion.off: The khaki shorts don't suit the occasion."],
  ),
  (
    'occasion.off',
    [blouse, piece('mini-skirt', .miniSkirt, .navy)],
    .jobInterview,
    ["-10 occasion.off: The navy mini skirt doesn't suit the occasion."],
  ),
  (
    'formality.shared',
    [polo, khakis, loafers],
    .everyday,
    ['+4 formality.shared: Everything is smart casual.'],
  ),
  (
    'formality.shared',
    [dressShirt, jeans, piece('sneakers', .sneakers, .white)],
    .everyday,
    ['+4 formality.shared: Everything is smart casual.'],
  ),
  (
    'formality.shared',
    [dressShirt, khakis, loafers],
    .jobInterview,
    ['+4 formality.shared: Everything is business.'],
  ),
  (
    'formality.shared',
    [polo, khakis],
    .jobInterview,
    ['+4 formality.shared: Everything is smart casual.'],
  ),
  (
    'formality.stretch',
    [sportsTop, piece('navy-jeans', .jeans, .navy)],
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
    [piece('sweater', .sweater, .gray), shorts],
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
    ['+3 suit.matched: A matching suit.'],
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
    'occasion.stretch',
    [dressShirt, jeans],
    .jobInterview,
    ['-6 occasion.stretch: The denim jeans are a stretch for the occasion.'],
  ),
  (
    'occasion.shoes',
    [dressShirt, suitTrousers, dressShoes],
    .jobInterview,
    ['+2 occasion.shoes: The black dress shoes suit the occasion.'],
  ),
  (
    'occasion.shoes',
    [dressShirt, suitTrousers, loafers],
    .jobInterview,
    ['+1 occasion.shoes: The brown loafers suit the occasion.'],
  ),
  ('occasion.shoes', [dressShirt, suitTrousers, boots], .jobInterview, []),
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
    'occasion.loud',
    [
      piece('blue-dress-shirt', .dressShirt, .lightBlue),
      piece('pink-chinos', .chinos, .pink),
    ],
    .jobInterview,
    ['-3 occasion.loud: The pink chinos or khakis are loud for the occasion.'],
  ),
  (
    'occasion.loud',
    [piece('sage-dress', .workDress, .sage)],
    .jobInterview,
    ['-3 occasion.loud: The sage work dress is loud for the occasion.'],
  ),
  (
    'occasion.waterproof',
    [piece('rain-jacket', .rainJacket, .yellow), whiteTee, jeans],
    .rainyDay,
    ['+6 occasion.waterproof: The yellow rain jacket keeps the rain off.'],
  ),
  (
    'occasion.boots',
    [whiteTee, jeans, boots],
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

  test('leggings go with a blouse', () {
    final idea = score([blouse, piece('leggings', .leggings, .black)]);
    expect(lines(idea), isNot(contains(contains('athletic.clash'))));
  });

  test('a tie goes only over a dress shirt, for a job interview', () {
    final tie = piece('tie', .tie, .burgundy);
    final otherTops = [blouse, piece('oxford', .casualShirt, .white), polo];
    final wardrobe = [
      suitJacket,
      ...otherTops,
      dressShirt,
      suitTrousers,
      dressShoes,
      tie,
    ];
    final interview = OutfitRanking(wardrobe, .jobInterview).ideas;
    expect(interview.first.ids, [
      'suit-jacket',
      'dress-shirt',
      'suit-trousers',
      'dress-shoes',
      'tie',
    ]);
    for (final top in otherTops) {
      expect(wearing(interview, top, tie), isEmpty);
    }
    for (final occasion in [
      Occasion.everyday,
      Occasion.dateNight,
      Occasion.rainyDay,
    ]) {
      expect(
        wearing(OutfitRanking(wardrobe, occasion).ideas, dressShirt, tie),
        isEmpty,
      );
    }
  });

  test('a belt goes only with a waist', () {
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
