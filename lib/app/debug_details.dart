import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hidden details for tuning the picks; Settings' Version row toggles them. Off at every launch.
final debugDetailsProvider = NotifierProvider<DebugDetails, bool>(
  DebugDetails.new,
);

class DebugDetails extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}
