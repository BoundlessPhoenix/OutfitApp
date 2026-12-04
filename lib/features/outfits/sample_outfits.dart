import 'package:flutter/widgets.dart';
import 'package:outfit_app/features/outfits/outfit_preview_models.dart';

// Placeholder data only: edit freely to try out looks; keep at least one outfit per occasion.

abstract final class SampleColors {
  static const navy = Color(0xFF1F2A44);
  static const white = Color(0xFFF7F7F5);
  static const denim = Color(0xFF3B5578);
  static const darkDenim = Color(0xFF26354D);
  static const grey = Color(0xFF9A9CA1);
  static const charcoal = Color(0xFF3C3F44);
  static const olive = Color(0xFF6B6F3A);
  static const brown = Color(0xFF6E4A2E);
  static const tan = Color(0xFFC49A6C);
  static const camel = Color(0xFFB98A55);
  static const black = Color(0xFF1C1C1E);
  static const cream = Color(0xFFEDE3CF);
  static const lightBlue = Color(0xFFAFC8E4);
  static const burgundy = Color(0xFF6D1F2F);
  static const yellow = Color(0xFFE9C341);
}

const sampleOccasions = <SampleOccasion>[
  SampleOccasion(
    label: 'Everyday',
    outfits: [
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Navy overshirt',
            slot: PieceSlot.outerwear,
            shape: PieceShape.jacket,
            color: SampleColors.navy,
          ),
          SamplePiece(
            name: 'White tee',
            slot: PieceSlot.top,
            shape: PieceShape.tee,
            color: SampleColors.white,
          ),
          SamplePiece(
            name: 'Dark jeans',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.darkDenim,
          ),
          SamplePiece(
            name: 'White sneakers',
            slot: PieceSlot.shoes,
            shape: PieceShape.sneakers,
            color: SampleColors.white,
          ),
        ],
        reasons: [
          'Navy and white are an easy, classic pair.',
          'Relaxed pieces suit an everyday plan.',
          'Sneakers keep it comfy for walking.',
        ],
      ),
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Grey sweater',
            slot: PieceSlot.top,
            shape: PieceShape.sweater,
            color: SampleColors.grey,
          ),
          SamplePiece(
            name: 'Olive chinos',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.olive,
          ),
          SamplePiece(
            name: 'Brown boots',
            slot: PieceSlot.shoes,
            shape: PieceShape.boots,
            color: SampleColors.brown,
          ),
        ],
        reasons: [
          'Grey goes with almost anything.',
          'Olive and brown share warm, earthy tones.',
        ],
      ),
    ],
  ),
  SampleOccasion(
    label: 'Job interview',
    outfits: [
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Charcoal blazer',
            slot: PieceSlot.outerwear,
            shape: PieceShape.jacket,
            color: SampleColors.charcoal,
          ),
          SamplePiece(
            name: 'Light blue shirt',
            slot: PieceSlot.top,
            shape: PieceShape.shirt,
            color: SampleColors.lightBlue,
          ),
          SamplePiece(
            name: 'Charcoal trousers',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.charcoal,
          ),
          SamplePiece(
            name: 'Black shoes',
            slot: PieceSlot.shoes,
            shape: PieceShape.dressShoes,
            color: SampleColors.black,
          ),
        ],
        reasons: [
          'A matching blazer and trousers look sharp.',
          'Light blue softens the dark suit.',
          'Every piece is at least smart-casual.',
        ],
      ),
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Cream blouse',
            slot: PieceSlot.top,
            shape: PieceShape.shirt,
            color: SampleColors.cream,
          ),
          SamplePiece(
            name: 'Black skirt',
            slot: PieceSlot.bottom,
            shape: PieceShape.skirt,
            color: SampleColors.black,
          ),
          SamplePiece(
            name: 'Black shoes',
            slot: PieceSlot.shoes,
            shape: PieceShape.dressShoes,
            color: SampleColors.black,
          ),
          SamplePiece(
            name: 'Tan tote',
            slot: PieceSlot.accessory,
            shape: PieceShape.bag,
            color: SampleColors.tan,
          ),
        ],
        reasons: [
          'Cream and black feel polished.',
          'A roomy tote fits your papers.',
        ],
      ),
    ],
  ),
  SampleOccasion(
    label: 'Date night',
    outfits: [
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Black leather jacket',
            slot: PieceSlot.outerwear,
            shape: PieceShape.jacket,
            color: SampleColors.black,
          ),
          SamplePiece(
            name: 'White tee',
            slot: PieceSlot.top,
            shape: PieceShape.tee,
            color: SampleColors.white,
          ),
          SamplePiece(
            name: 'Black jeans',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.black,
          ),
          SamplePiece(
            name: 'Black boots',
            slot: PieceSlot.shoes,
            shape: PieceShape.boots,
            color: SampleColors.black,
          ),
        ],
        reasons: [
          'Black and white is bold but simple.',
          'Leather adds an evening edge.',
        ],
      ),
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Burgundy sweater',
            slot: PieceSlot.top,
            shape: PieceShape.sweater,
            color: SampleColors.burgundy,
          ),
          SamplePiece(
            name: 'Camel skirt',
            slot: PieceSlot.bottom,
            shape: PieceShape.skirt,
            color: SampleColors.camel,
          ),
          SamplePiece(
            name: 'Brown boots',
            slot: PieceSlot.shoes,
            shape: PieceShape.boots,
            color: SampleColors.brown,
          ),
        ],
        reasons: [
          'Burgundy and camel are a warm match.',
          'Boots tie the browns together.',
        ],
      ),
    ],
  ),
  SampleOccasion(
    label: 'Rainy day',
    outfits: [
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Yellow raincoat',
            slot: PieceSlot.outerwear,
            shape: PieceShape.jacket,
            color: SampleColors.yellow,
          ),
          SamplePiece(
            name: 'Grey sweater',
            slot: PieceSlot.top,
            shape: PieceShape.sweater,
            color: SampleColors.grey,
          ),
          SamplePiece(
            name: 'Blue jeans',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.denim,
          ),
          SamplePiece(
            name: 'Black boots',
            slot: PieceSlot.shoes,
            shape: PieceShape.boots,
            color: SampleColors.black,
          ),
        ],
        reasons: [
          'A raincoat keeps you dry.',
          'Boots handle puddles.',
          'A bright coat lifts a grey day.',
        ],
      ),
      SampleOutfit(
        pieces: [
          SamplePiece(
            name: 'Navy raincoat',
            slot: PieceSlot.outerwear,
            shape: PieceShape.jacket,
            color: SampleColors.navy,
          ),
          SamplePiece(
            name: 'White tee',
            slot: PieceSlot.top,
            shape: PieceShape.tee,
            color: SampleColors.white,
          ),
          SamplePiece(
            name: 'Charcoal trousers',
            slot: PieceSlot.bottom,
            shape: PieceShape.trousers,
            color: SampleColors.charcoal,
          ),
          SamplePiece(
            name: 'Brown boots',
            slot: PieceSlot.shoes,
            shape: PieceShape.boots,
            color: SampleColors.brown,
          ),
          SamplePiece(
            name: 'Black tote',
            slot: PieceSlot.accessory,
            shape: PieceShape.bag,
            color: SampleColors.black,
          ),
        ],
        reasons: [
          'Navy and charcoal hide rain spots.',
          'Boots keep your feet dry.',
          'A shoulder tote leaves a hand free for an umbrella.',
        ],
      ),
    ],
  ),
];
