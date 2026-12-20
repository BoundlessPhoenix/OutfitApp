import 'dart:math' as math;
import 'dart:typed_data';

import 'package:outfit_engine/src/generate/outfit_idea.dart';
import 'package:outfit_engine/src/generate/scoring.dart';
import 'package:outfit_engine/src/generate/wardrobe_piece.dart';
import 'package:outfit_engine/src/model/clothing_category.dart';
import 'package:outfit_engine/src/rules/garment_types.dart';
import 'package:outfit_engine/src/rules/occasions.dart';
import 'package:outfit_engine/src/rules/style_rules.dart';

/// A wardrobe's outfit ideas for an occasion: best first, poor ones last.
final class OutfitRanking {
  /// Throws an [ArgumentError] if two pieces share an id.
  OutfitRanking(Iterable<WardrobePiece> pieces, Occasion occasion)
    : ideas = List.unmodifiable(_Ranker(pieces, occasion).rank());

  /// Empty when no top with bottoms, or dress, is owned.
  final List<OutfitIdea> ideas;

  /// Wraps around after the last idea; null when there are none.
  OutfitIdea? ideaAt(int index) =>
      ideas.isEmpty ? null : ideas[index % ideas.length];
}

final class _Outfit {
  _Outfit(this.pieces, this.score, this.poor);

  /// In body order.
  final List<Profile> pieces;
  final int score;
  final bool poor;

  /// Acceptable first, then by score, fewer pieces, and ids in body order.
  static int compare(_Outfit a, _Outfit b) {
    if (a.poor != b.poor) return a.poor ? 1 : -1;
    if (a.score != b.score) return b.score - a.score;
    if (a.pieces.length != b.pieces.length) {
      return a.pieces.length - b.pieces.length;
    }
    for (var i = 0; i < a.pieces.length; i++) {
      final byId = a.pieces[i].index - b.pieces[i].index;
      if (byId != 0) return byId;
    }
    return 0;
  }
}

final class _Ranker {
  _Ranker(Iterable<WardrobePiece> input, this.occasion) {
    final sorted = input.toList()..sort((a, b) => a.id.compareTo(b.id));
    for (final (i, piece) in sorted.indexed) {
      if (i > 0 && piece.id == sorted[i - 1].id) {
        throw ArgumentError.value(piece.id, 'pieces', 'repeated id');
      }
      profiles.add(Profile(piece, i, occasion));
      pools[piece.category.index].add(profiles.last);
    }
    final n = profiles.length;
    _points = Int32List(n * n);
    _poor = Uint8List(n * n);
    final t = Tally();
    for (var i = 0; i < n; i++) {
      final a = profiles[i];
      _solo.add(_soloPoints(a));
      for (var j = i + 1; j < n; j++) {
        final b = profiles[j];
        if (a.category == b.category) continue;
        t
          ..points = 0
          ..poor = 0;
        if (a.category.index < b.category.index) {
          pairRules(a, b, t);
        } else {
          pairRules(b, a, t);
        }
        _points[i * n + j] = _points[j * n + i] = t.points;
        _poor[i * n + j] = _poor[j * n + i] = t.poor;
      }
    }
  }

  // Sorts a candidate that is off the occasion or poor with the core last.
  static const _poorLast = 1 << 20;

  final Occasion occasion;
  final profiles = <Profile>[];
  final pools = [for (final _ in ClothingCategory.values) <Profile>[]];
  final _solo = <int>[];
  late final Int32List _points;
  late final Uint8List _poor;

  List<Profile> _pool(ClothingCategory category) => pools[category.index];

  List<OutfitIdea> rank() {
    final bases = [
      for (final top in _pool(.top))
        for (final bottom in _pool(.bottom)) _evaluate([top, bottom]),
      for (final dress in _pool(.dress)) _evaluate([dress]),
    ]..sort(_Outfit.compare);
    final outfits = [
      for (final base in bases.take(keptBases)) ..._complete(base.pieces),
    ]..sort(_Outfit.compare);
    return [
      for (final outfit in [
        ..._spread(outfits.where((outfit) => !outfit.poor)),
        ..._spread(outfits.where((outfit) => outfit.poor)),
      ])
        _idea(outfit),
    ];
  }

  OutfitIdea _idea(_Outfit outfit) {
    final idea = explain(outfit.pieces, occasion);
    assert(idea.score == outfit.score && idea.poor == outfit.poor);
    return idea;
  }

  int _soloPoints(Profile p) {
    final t = Tally();
    soloRules(p, occasion, t);
    return t.points + StyleRule.occasionStretch.points * p.gap;
  }

  _Outfit _evaluate(List<Profile> pieces) {
    final t = Tally();
    for (var i = 0; i < pieces.length; i++) {
      final row = pieces[i].index * profiles.length;
      for (var j = i + 1; j < pieces.length; j++) {
        t.points += _points[row + pieces[j].index];
        t.poor += _poor[row + pieces[j].index];
      }
    }
    outfitRules(pieces, occasion, t);
    return _Outfit(pieces, t.points, t.poor > 0);
  }

  /// [base]'s best two outfits, with shoes and any helpful layer or accessory.
  List<_Outfit> _complete(List<Profile> base) {
    final shoes = _pool(.shoes);
    final outfits = <_Outfit>[];
    for (final pair
        in shoes.isEmpty ? [null] : _best(shoes, base, triedShoes)) {
      final core = _evaluate([...base, ?pair]);
      final layers = _helpful(core, [
        for (final layer in _best(
          _pool(.outerwear).where((layer) => _fits(layer, core.pieces)),
          core.pieces,
          triedOptionals,
        ))
          [layer, ...core.pieces],
      ]);
      final extras = _helpful(core, [
        for (final extra in _best(
          _pool(.accessory).where((extra) => _fits(extra, core.pieces)),
          core.pieces,
          triedOptionals,
        ))
          [...core.pieces, extra],
      ]);
      outfits.addAll([core, ...layers, ...extras]);
      if (layers.isNotEmpty && extras.isNotEmpty) {
        final both = _evaluate([
          ...layers.first.pieces,
          extras.first.pieces.last,
        ]);
        if (_Outfit.compare(both, layers.first) < 0 &&
            _Outfit.compare(both, extras.first) < 0) {
          outfits.add(both);
        }
      }
    }
    return (outfits..sort(_Outfit.compare)).take(keptPerBase).toList();
  }

  /// The [count] of [pool] likeliest to suit [core], by pair and solo points.
  List<Profile> _best(Iterable<Profile> pool, List<Profile> core, int count) {
    final best = <Profile>[];
    final keys = <int>[];
    for (final x in pool) {
      var key = _solo[x.index];
      var poor = x.gap > 1;
      for (final c in core) {
        key += _points[x.index * profiles.length + c.index];
        if (_poor[x.index * profiles.length + c.index] > 0) poor = true;
      }
      if (poor) key -= _poorLast;
      var at = best.length;
      while (at > 0 && key > keys[at - 1]) {
        at--;
      }
      if (at == count) continue;
      best.insert(at, x);
      keys.insert(at, key);
      if (best.length > count) {
        best.removeLast();
        keys.removeLast();
      }
    }
    return best;
  }

  /// The tried outfits that beat [core] in its own tier, best first.
  List<_Outfit> _helpful(_Outfit core, List<List<Profile>> tried) => [
    for (final pieces in tried)
      if (_evaluate(pieces) case final outfit
          when outfit.score > core.score && outfit.poor == core.poor)
        outfit,
  ]..sort(_Outfit.compare);

  /// Whether [extra] has the shirt, occasion or waist it needs.
  bool _fits(Profile extra, List<Profile> core) =>
      (!extra.has(GarmentFact.needsCollar) ||
          (occasion.level.min >= extra.type.level.min &&
              core.any((p) => p.has(GarmentFact.collar)))) &&
      (!extra.has(GarmentFact.suit) ||
          core.any(
            (p) =>
                p.has(GarmentFact.shirt) &&
                p.type.level.gap(extra.type.level) == 0,
          )) &&
      (!extra.has(GarmentFact.needsWaist) ||
          core.any((p) => p.has(GarmentFact.waist)));

  /// [tier] reordered so a look rarely returns within [spreadWindow] ideas.
  static List<_Outfit> _spread(Iterable<_Outfit> tier) {
    final left = tier.toList();
    final taken = <_Outfit>[];
    while (left.isNotEmpty) {
      final recent = taken.sublist(math.max(0, taken.length - spreadWindow));
      var best = 0;
      var bestScore = _adjusted(left.first, recent);
      // Adjusted scores never beat raw ones, and raw scores only fall.
      for (var i = 1; i < left.length && left[i].score > bestScore; i++) {
        final score = _adjusted(left[i], recent);
        if (score > bestScore) {
          best = i;
          bestScore = score;
        }
      }
      taken.add(left.removeAt(best));
    }
    return taken;
  }

  static int _adjusted(_Outfit outfit, List<_Outfit> recent) {
    var score = outfit.score;
    for (final p in outfit.pieces) {
      if (recent.any((idea) => idea.pieces.any(p.sameLook))) {
        score -= switch (p.category) {
          ClothingCategory.top ||
          ClothingCategory.bottom ||
          ClothingCategory.dress => repeatedMainLook,
          _ => repeatedOtherLook,
        };
      }
    }
    return score;
  }
}
