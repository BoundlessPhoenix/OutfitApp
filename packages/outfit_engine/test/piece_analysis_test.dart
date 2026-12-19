import 'package:outfit_engine/outfit_engine.dart';
import 'package:test/test.dart';

void main() {
  test('PieceAnalysis compares by value, colors included', () {
    PieceAnalysis analysis(int share) => PieceAnalysis(
      colors: [MeasuredColor(l: 1223, a: -4, b: -318, share: share)],
      edge: 643,
      strong: 173,
      fragmentation: 78,
      aspect: 158,
      twoRun: 5461,
      legs: 4755,
      p3: false,
    );
    expect(analysis(8200), analysis(8200));
    expect(analysis(8200).hashCode, analysis(8200).hashCode);
    expect(analysis(8200), isNot(analysis(8100)));
  });
}
