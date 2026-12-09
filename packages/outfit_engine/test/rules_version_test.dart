import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

void main() {
  test('rulesVersion is pinned; bumping it must be a deliberate edit', () {
    expect(rulesVersion, 1);
  });
}
