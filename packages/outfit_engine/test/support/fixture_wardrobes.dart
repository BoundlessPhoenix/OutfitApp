import 'package:outfit_engine/outfit_engine.dart';
import 'package:outfit_engine/src/generate/scoring.dart';

import 'colors.dart';

/// Solid in [color], a print with [second], or unmeasured without a color.
WardrobePiece piece(
  String id,
  GarmentType type, [
  PaletteColor? color,
  PaletteColor? second,
]) => WardrobePiece(
  id: id,
  type: type,
  analysis: color == null
      ? null
      : second == null
      ? analysisOf([sampleOf(color)])
      : analysisOf(
          [sampleOf(color, share: 6500), sampleOf(second, share: 3500)],
          edge: 2500,
          strong: 1500,
        ),
);

/// Body order: category, then id.
int compareBodyOrder(WardrobePiece a, WardrobePiece b) {
  final byCategory = a.category.index.compareTo(b.category.index);
  return byCategory != 0 ? byCategory : a.id.compareTo(b.id);
}

/// [outfit] scored as the ranking scores its ideas.
OutfitIdea score(
  List<WardrobePiece> outfit, [
  Occasion occasion = Occasion.everyday,
]) {
  final sorted = outfit.toList()..sort(compareBodyOrder);
  return explain([
    for (final (i, piece) in sorted.indexed) Profile(piece, i, occasion),
  ], occasion);
}

List<String> lines(OutfitIdea idea) => [
  for (final contribution in idea.contributions) '$contribution',
];

final menswear = [
  piece('tee-white', .tShirt, .white),
  piece('polo-navy', .polo, .navy),
  piece('oxford-blue', .casualShirt, .lightBlue),
  piece('flannel-red', .casualShirt, .red, .navy),
  piece('shirt-white', .dressShirt, .white),
  piece('sweater-gray', .sweater, .gray),
  piece('hoodie-charcoal', .sweatshirt, .charcoal),
  piece('jeans-denim', .jeans, .denim),
  piece('chinos-khaki', .chinos, .khaki),
  piece('trousers-charcoal', .suitTrousers, .charcoal),
  piece('shorts-navy', .shorts, .navy),
  piece('suit-jacket-charcoal', .suitJacket, .charcoal),
  piece('blazer-navy', .blazer, .navy),
  piece('coat-tan', .woolCoat, .tan),
  piece('rain-jacket-olive', .rainJacket, .olive),
  piece('shoes-black', .dressShoes, .black),
  piece('loafers-brown', .loafers, .brown),
  piece('sneakers-white', .sneakers, .white),
  piece('boots-brown', .boots, .darkBrown),
  piece('tie-burgundy', .tie, .burgundy),
  piece('belt-brown', .belt, .brown),
  piece('watch-silver', .jewelry, .lightGray),
];

final womenswear = [
  piece('blouse-cream', .blouse, .cream),
  piece('tee-black', .tShirt, .black),
  piece('tank-white', .tankTop, .white),
  piece('crop-pink', .cropTop, .pink),
  piece('sweater-beige', .sweater, .beige),
  piece('jeans-light', .jeans, .lightBlue),
  piece('trousers-black', .dressTrousers, .black),
  piece('skirt-print', .kneeLengthSkirt, .navy, .pink),
  piece('maxi-skirt-sage', .maxiSkirt, .sage),
  piece('mini-skirt-denim', .miniSkirt, .denim),
  piece('dress-black', .cocktailDress, .black),
  piece('dress-floral', .maxiDress, .pink, .green),
  piece('dress-navy', .workDress, .navy),
  piece('denim-jacket', .denimJacket, .denim),
  piece('trench-beige', .trenchCoat, .beige),
  piece('leather-jacket', .leatherJacket, .black),
  piece('cardigan-cream', .cardigan, .cream),
  piece('heels-black', .heels, .black),
  piece('flats-beige', .flats, .beige),
  piece('sneakers-white', .sneakers, .white),
  piece('sandals-tan', .sandals, .tan),
  piece('boots-black', .boots, .black),
  piece('bag-tan', .bag, .tan),
  piece('scarf-red', .scarf, .red),
  piece('earrings-gold', .jewelry, .mustard),
  piece('sunglasses-black', .sunglasses, .black),
];

/// Few pieces, loud colors, sportswear and one piece not measured yet.
final mixed = [
  piece('tee-red', .tShirt, .red),
  piece('hoodie-hot-pink', .sweatshirt, .hotPink),
  piece('sports-top-black', .sportsTop, .black),
  piece('top-unmeasured', .otherTop),
  piece('chinos-pink', .chinos, .pink),
  piece('sports-shorts-black', .sportsShorts, .black),
  piece('leggings-black', .leggings, .black),
  piece('joggers-gray', .joggers, .gray),
  piece('dress-yellow', .casualDress, .yellow),
  piece('puffer-black', .puffer, .black),
  piece('rain-jacket-yellow', .rainJacket, .yellow),
  piece('trainers-white', .sportsShoes, .white),
  piece('flip-flops-blue', .flipFlops, .blue),
  piece('cap-red', .cap, .red),
];

/// [count] pieces cycling through every type and color, every fifth a print.
List<WardrobePiece> generatedWardrobe(int count) => [
  for (var i = 0; i < count; i++)
    piece(
      'p${'$i'.padLeft(4, '0')}',
      GarmentType.values[i * 7 % GarmentType.values.length],
      PaletteColor.values[i * 11 % PaletteColor.values.length],
      i % 5 == 0
          ? PaletteColor.values[i * 3 % PaletteColor.values.length]
          : null,
    ),
];
