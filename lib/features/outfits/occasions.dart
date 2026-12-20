import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outfit_engine/outfit_engine.dart';

/// The occasion the outfits are ranked for. Everyday at every launch; in memory only.
final selectedOccasionProvider = NotifierProvider<SelectedOccasion, Occasion>(
  SelectedOccasion.new,
);

class SelectedOccasion extends Notifier<Occasion> {
  @override
  Occasion build() => Occasion.everyday;

  void choose(Occasion occasion) => state = occasion;
}

extension OccasionUi on Occasion {
  /// Shown on the occasion's tile; should read literally (a briefcase for work).
  IconData get icon => switch (this) {
    Occasion.everyday => CupertinoIcons.calendar,
    Occasion.jobInterview => CupertinoIcons.briefcase,
    Occasion.dateNight => CupertinoIcons.moon_stars,
    Occasion.rainyDay => CupertinoIcons.cloud_rain,
  };
}
