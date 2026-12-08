import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/core/data/song_database.dart';
import 'package:phigros_toolbox/core/evaluator/evaluator.dart';
import 'package:phigros_toolbox/core/rks/rks_calculator.dart';
import 'package:phigros_toolbox/core/save/local_save_parser.dart';

void main() {
  late SongDatabase database;

  setUpAll(() {
    database = SongDatabase.fromJson(
      jsonDecode(File('assets/data/songdata.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  test('评价器输出完整且分数在范围内', () {
    final parsed = LocalSaveParser.parse(
      File('test/fixtures/full_save.xml').readAsStringSync(),
    );
    final rks = calculateRks(parsed.scores, database);
    final result = Evaluator.evaluate(
      scores: parsed.scores,
      otherEntries: parsed.otherEntries,
      database: database,
      rks: rks,
    );

    expect(result.totalScore, inInclusiveRange(0, 100));
    expect(result.dimensions, hasLength(8));
    expect(result.title, isNotEmpty);
    expect(result.summary, contains('综合评分'));
    expect(result.highlights, isNotEmpty);
    expect(result.stats['rks'], rks.rks.toStringAsFixed(2));
    expect(result.stats['B27'], '${rks.top27.length}');
    for (final dimension in result.dimensions) {
      expect(dimension.score, inInclusiveRange(0, 100));
      expect(dimension.comment, isNotEmpty);
    }
  });
}
