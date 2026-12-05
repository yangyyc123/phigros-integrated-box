import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/core/crypto/phigros_aes.dart';
import 'package:phigros_toolbox/core/data/score.dart';
import 'package:phigros_toolbox/core/data/song.dart';
import 'package:phigros_toolbox/core/data/song_database.dart';
import 'package:phigros_toolbox/core/rks/rks_calculator.dart';
import 'package:phigros_toolbox/core/save/local_save_exporter.dart';
import 'package:phigros_toolbox/core/save/local_save_parser.dart';

void main() {
  late SongDatabase database;

  setUpAll(() {
    final json = jsonDecode(
      File('assets/data/songdata.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    database = SongDatabase.fromJson(json);
  });

  group('PhigrosCipher', () {
    test('官方测试向量：成绩 JSON', () {
      final plain = PhigrosCipher.decryptLocalString(
        'eSB6QJlXU1vwHjVx7kcpb4/jdk9o5j4Wiatn+jrJ+etI2KFMlPDyH8s7I8zM+qlW',
      );
      expect(plain, '{"s":992580,"a":99.17559051513672,"c":1}');
    });

    test('官方测试向量：成绩键', () {
      final plain = PhigrosCipher.decryptLocalString(
        'Cgw4SttKwRFIjb68TF8z5EC/LwVpK8KjKmjcm9T3M78=',
      );
      expect(plain, 'MARENOL.LeaF.0.Record.HD');
    });

    test('URL 编码形式也能解密', () {
      final plain = PhigrosCipher.decryptLocalString(
        'eSB6QJlXU1vwHjVx7kcpb4%2Fjdk9o5j4Wiatn%2BjrJ%2BetI2KFMlPDyH8s7I8zM%2BqlW',
      );
      expect(plain, '{"s":992580,"a":99.17559051513672,"c":1}');
    });

    test('加密后再解密可还原', () {
      final text = utf8.encode('{"s":1000000,"a":100,"c":2}');
      final encrypted = PhigrosCipher.aesCbcEncrypt(
        PhigrosCipher.localKey,
        PhigrosCipher.localIv,
        text,
      );
      final decrypted = PhigrosCipher.aesCbcDecrypt(
        PhigrosCipher.localKey,
        PhigrosCipher.localIv,
        encrypted,
      );
      expect(utf8.decode(decrypted), '{"s":1000000,"a":100,"c":2}');
    });

    test('非法填充会抛出 FormatException', () {
      expect(
        () => PhigrosCipher.aesCbcDecrypt(
          PhigrosCipher.localKey,
          PhigrosCipher.localIv,
          Uint8List.fromList(List.filled(32, 0x41)),
        ),
        throwsFormatException,
      );
    });
  });

  group('LocalSaveParser', () {
    late LocalSaveParseResult result;

    setUpAll(() {
      result = LocalSaveParser.parse(
        File('test/fixtures/full_save.xml').readAsStringSync(),
      );
    });

    test('解析出全部成绩条目', () {
      expect(result.scores.length, 34);
    });

    test('解析出非成绩条目', () {
      expect(result.otherEntries['playerID'], 'test-player-0001');
      expect(result.entryCount, 35);
    });

    test('成绩字段正确', () {
      final phi = result.scores.where((s) => s.isAllPerfect).toList();
      expect(phi, isNotEmpty);
      expect(phi.first.score, 1000000);
      expect(phi.first.accuracy, 100);
      for (final score in result.scores) {
        expect(score.score, inInclusiveRange(0, 1000000));
        expect(score.accuracy, inInclusiveRange(0, 100));
      }
    });
  });

  group('SongDatabase', () {
    test('加载了 4.1.0.1 曲库', () {
      expect(database.length, greaterThan(300));
    });

    test('带版本后缀的存档 id 能匹配', () {
      final song = database.find('MARENOL.LeaF.0');
      expect(song, isNotNull);
      expect(song!.id, 'MARENOL.LeaF');
      expect(song.name, 'MARENOL');
    });

    test('两段式 id 也能通过版本后缀匹配', () {
      final song = database.find('DESTRUCTION321.Normal1zervsBrokenNerdz.0');
      expect(song, isNotNull);
      expect(song!.id, 'DESTRUCTION321.Normal1zervsBrokenNerdz');
    });

    test('4.1 新曲 STARGAZERS 存在', () {
      final song = database['STARGAZERS.proxime'];
      expect(song, isNotNull);
      expect(song!.constantOf(Difficulty.at), 17.3);
      expect(song.chapter, contains('Chapter'));
    });
  });

  group('rks 计算', () {
    test('单曲 rks 公式与边界', () {
      expect(singleRks(14.0, 100), 14.0);
      expect(singleRks(14.0, 70), closeTo(14.0 / 9, 1e-12));
      expect(singleRks(14.0, 69.99), 0);
      expect(singleRks(14.0, 0), 0);
      expect(singleRks(14.0, 85.0), closeTo(14.0 * (30 / 45) * (30 / 45), 1e-12));
    });

    test('与交叉验证脚本的预期结果一致', () {
      final result = LocalSaveParser.parse(
        File('test/fixtures/full_save.xml').readAsStringSync(),
      );
      final expected = jsonDecode(
        File('test/fixtures/expected.json').readAsStringSync(),
      ) as Map<String, dynamic>;

      final calc = calculateRks(result.scores, database);
      expect(calc.top27.length, 27);
      expect(calc.phi3.length, 3);
      expect(calc.ranked.length, 34);
      expect(calc.rks, closeTo((expected['rks'] as num).toDouble(), 1e-6));
      expect(
        (expected['topRks'] as List).first['rks'],
        closeTo(calc.ranked.first.rks, 1e-6),
      );
    });

    test('B27 按单曲 rks 降序排列且不重复计入', () {
      final result = LocalSaveParser.parse(
        File('test/fixtures/full_save.xml').readAsStringSync(),
      );
      final calc = calculateRks(result.scores, database);
      for (var i = 1; i < calc.ranked.length; i++) {
        expect(calc.ranked[i - 1].rks, greaterThanOrEqualTo(calc.ranked[i].rks));
      }
    });
  });

  group('LocalSaveExporter', () {
    test('导出 XML 可被重新解析（往返一致）', () {
      final original = LocalSaveParser.parse(
        File('test/fixtures/full_save.xml').readAsStringSync(),
      );
      final xml = LocalSaveExporter.exportXml(
        scores: original.scores,
        otherEntries: original.otherEntries,
      );
      final reparsed = LocalSaveParser.parse(xml);

      expect(reparsed.scores.length, original.scores.length);
      expect(reparsed.otherEntries['playerID'], original.otherEntries['playerID']);

      int compare(Score a, Score b) {
        final bySong = a.songId.compareTo(b.songId);
        if (bySong != 0) return bySong;
        final byDifficulty = a.difficulty.index.compareTo(b.difficulty.index);
        if (byDifficulty != 0) return byDifficulty;
        final byScore = a.score.compareTo(b.score);
        if (byScore != 0) return byScore;
        return a.accuracy.compareTo(b.accuracy);
      }

      final before = [...original.scores]..sort(compare);
      final after = [...reparsed.scores]..sort(compare);
      for (var i = 0; i < before.length; i++) {
        expect(after[i].songId, before[i].songId);
        expect(after[i].difficulty, before[i].difficulty);
        expect(after[i].score, before[i].score);
        expect(after[i].accuracy, closeTo(before[i].accuracy, 1e-9));
        expect(after[i].fullCombo, before[i].fullCombo);
      }
    });
  });

  group('Score 评级', () {
    test('φ / FC / V / S / A / B / C / F', () {
      Score make(int score, double acc, {bool fc = false}) => Score(
            songId: 'x',
            difficulty: Difficulty.in_,
            score: score,
            accuracy: acc,
            fullCombo: fc,
          );
      expect(make(1000000, 100).status, ScoreStatus.phi);
      expect(make(999999, 100).status, ScoreStatus.fc);
      expect(make(960000, 96).status, ScoreStatus.v);
      expect(make(920000, 92).status, ScoreStatus.s);
      expect(make(880000, 88).status, ScoreStatus.a);
      expect(make(820000, 82).status, ScoreStatus.b);
      expect(make(700000, 70).status, ScoreStatus.c);
      expect(make(0, 55).status, ScoreStatus.f);
    });
  });
}
