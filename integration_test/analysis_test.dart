import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:outfit_app/data/imaging/piece_analyzer.dart';

import '../test/data/imaging/analysis_pins.dart';

// The unit test's pins, so this device's arithmetic must match Windows and CI.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: (scene, pinned))
      in analysisPins.entries) {
    testWidgets('$name analyzes as pinned', (_) async {
      expect(analyzeCutout(sceneCutout(scene)), pinned);
    });
  }
}
