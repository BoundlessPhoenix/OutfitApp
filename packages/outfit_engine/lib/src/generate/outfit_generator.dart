import 'package:outfit_engine/src/generate/outfit_idea.dart';

/// A fixed sequence of outfit ideas; "show more" is a higher index.
abstract interface class OutfitGenerator {
  /// The idea at [index] (0-based), or null when no outfit is possible.
  OutfitIdea? ideaAt(int index);
}
