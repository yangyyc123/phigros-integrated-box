import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/core/cloud/cloud_save_parser.dart';
import 'package:phigros_toolbox/core/data/song.dart';

void main() {
  test('解析云存档示例（5 条目 zip）', () {
    final bytes =
        File('test/fixtures/cloud-save-example.zip').readAsBytesSync();
    final save = CloudSaveParser.parse(bytes);

    expect(save, isNotNull);
    expect(save!.scores, isNotEmpty);

    final first = save.scores.first;
    expect(first.songId, 'Glaciaxion.SunsetRay.0');
    expect(first.difficulty, Difficulty.ez);
    expect(first.score, 1000000);
    expect(first.accuracy, closeTo(100, 0.01));

    // 样本包含 3 首曲目、每首 3 个难度。
    expect(save.scores.length, 9);
    final difficulties = save.scores
        .where((r) => r.songId == 'Glaciaxion.SunsetRay.0')
        .map((r) => r.difficulty)
        .toSet();
    expect(difficulties, {Difficulty.ez, Difficulty.hd, Difficulty.in_});
  });
}
