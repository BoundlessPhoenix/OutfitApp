import 'package:cupertino_ui/cupertino_ui.dart';

@immutable
final class Occasion {
  const Occasion({required this.label, required this.icon});

  final String label;

  /// Shown on the occasion's tile; should read literally (a briefcase for work).
  final IconData icon;
}

/// The occasion sheet's choices; picks ignore them until the smart recommender.
const occasions = <Occasion>[
  Occasion(label: 'Everyday', icon: CupertinoIcons.calendar),
  Occasion(label: 'Job Interview', icon: CupertinoIcons.briefcase),
  Occasion(label: 'Date Night', icon: CupertinoIcons.moon_stars),
  Occasion(label: 'Rainy Day', icon: CupertinoIcons.cloud_rain),
];
