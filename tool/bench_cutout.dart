// Cutout timings on synthetic photos. AOT: dart compile exe tool/bench_cutout.dart
import 'dart:io';

import 'package:outfit_app/data/imaging/cutout_pipeline.dart';

import '../test/data/imaging/scenes.dart';

void main(List<String> args) {
  final runs = args.isEmpty ? 5 : int.parse(args.first);
  const params = CutoutParams();
  for (final (width, height) in const [(2048, 1536), (4032, 3024)]) {
    final jpeg = renderScene(whiteOnDark(width: width, height: height))
        .jpeg(quality: 92);
    stdout.writeln('${width}x$height JPEG, ${jpeg.length ~/ 1024} KB');
    runCutout(jpeg);

    final stages = <String, List<int>>{
      'decode': [],
      'mask': [],
      'refine': [],
      'png': [],
      'original': [],
      'total': [],
    };
    for (var i = 0; i < runs; i++) {
      final clock = Stopwatch()..start();
      int lap() {
        final ms = clock.elapsedMilliseconds;
        clock.reset();
        return ms;
      }

      final source = decodeSource(jpeg, params)!;
      stages['decode']!.add(lap());
      final coarse = cutCoarse(source.image, params);
      stages['mask']!.add(lap());
      final cut = refineCutout(source.image, coarse, params);
      stages['refine']!.add(lap());
      encodeCutout(cut.image, params);
      stages['png']!.add(lap());
      if (!source.inputIsUprightJpeg) encodeOriginal(source.image, params);
      stages['original']!.add(lap());

      final result = runCutout(jpeg);
      stages['total']!.add(lap());
      if (result.status != CutoutStatus.ok) {
        stderr.writeln('unexpected status: ${result.status}');
      }
    }
    for (final MapEntry(:key, :value) in stages.entries) {
      final sorted = [...value]..sort();
      stdout.writeln(
        '  ${key.padRight(9)} median ${sorted[sorted.length ~/ 2]} ms, '
        'min ${sorted.first} ms',
      );
    }
  }
}
