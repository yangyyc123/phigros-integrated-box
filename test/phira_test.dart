import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/core/chart/chart.dart';
import 'package:phigros_toolbox/core/chart/rpe_parser.dart';
import 'package:phigros_toolbox/core/phira/phira_chart.dart';

void main() {
  group('PhiraChart', () {
    test('解析 ChartView 字段', () {
      final chart = PhiraChart.fromJson(<String, dynamic>{
        'id': 86117,
        'name': 'OMG',
        'level': 'AT Lv.16',
        'difficulty': 16.0,
        'charter': 'F!nn',
        'composer': 'Dopam!ne vs. zEnsEn',
        'illustrator': '古テ壱',
        'description': '本人上传',
        'ranked': false,
        'reviewed': true,
        'stable': false,
        'stableRequest': false,
        'hidden': false,
        'illustration': 'https://phira.5wyxi.com/files/a',
        'preview': 'https://phira.5wyxi.com/files/b',
        'file': 'https://phira.5wyxi.com/files/c',
        'uploader': 4650,
        'tags': ['regular'],
        'rating': 0.8184905,
        'ratingCount': 3,
        'created': '2026-12-04T15:29:37.453441Z',
        'updated': '2026-12-05T06:50:26.965214426Z',
        'chartUpdated': '2026-12-04T15:29:37.453441Z',
      });

      expect(chart.id, 86117);
      expect(chart.name, 'OMG');
      expect(chart.difficulty, 16.0);
      expect(chart.tags, ['regular']);
      expect(chart.rating, closeTo(0.8184905, 1e-9));
      expect(chart.created, isNotNull);
      expect(chart.statusLabel, '已审核');
    });
  });

  group('RpeParser', () {
    test('识别 RPE 格式', () {
      expect(
        RpeParser.looksLikeRpe(<String, dynamic>{
          'BPMList': <dynamic>[],
        }),
        isTrue,
      );
      expect(
        RpeParser.looksLikeRpe(<String, dynamic>{'formatVersion': 3}),
        isFalse,
      );
    });

    test('转换拍坐标、类型与位置', () {
      final chart = RpeParser.tryParse(<String, dynamic>{
        'BPMList': [
          {'bpm': 120, 'startTime': [0, 0, 1]},
          {'bpm': 180, 'startTime': [8, 0, 1]},
        ],
        'META': {
          'name': 'Test Chart',
          'composer': 'Composer',
          'charter': 'Charter',
          'level': 'IN Lv.12',
          'offset': 0.1,
        },
        'judgeLineList': [
          {
            'notes': [
              // 0 拍：Tap
              {'type': 1, 'startTime': [0, 0, 1], 'positionX': 0},
              // 0.5 拍：Hold，持续到 1 拍
              {
                'type': 2,
                'startTime': [0, 1, 2],
                'endTime': [1, 0, 1],
                'positionX': 675,
              },
              // 2 拍：Flick（RPE 3 = Flick）
              {'type': 3, 'startTime': [2, 0, 1], 'positionX': -675},
              // 3 拍：Drag（RPE 4 = Drag）
              {'type': 4, 'startTime': [3, 0, 1], 'positionX': 337.5},
            ],
          },
        ],
      });

      expect(chart, isNotNull);
      expect(chart!.title, 'Test Chart');
      expect(chart.charter, 'Charter');
      expect(chart.noteCount, 4);

      final notes = chart.allNotes;
      expect(notes[0].time, 0);
      expect(notes[1].time, 16); // 0.5 拍 × 32
      expect(notes[1].holdTime, 16); // 持续 0.5 拍
      expect(notes[2].time, 64); // 2 拍 × 32
      expect(notes[3].time, 96); // 3 拍 × 32

      expect(notes[0].type, NoteType.tap);
      expect(notes[1].type, NoteType.hold);
      expect(notes[2].type, NoteType.flick);
      expect(notes[3].type, NoteType.drag);

      expect(notes[0].positionX, closeTo(0, 1e-9));
      expect(notes[1].positionX, closeTo(1, 1e-9));
      expect(notes[2].positionX, closeTo(-1, 1e-9));
      expect(notes[3].positionX, closeTo(0.5, 1e-9));
    });

    test('官方格式不会被误判为 RPE', () {
      final chart = RpeParser.tryParse(<String, dynamic>{
        'formatVersion': 3,
        'offset': 0,
        'judgeLineList': [
          {
            'bpm': 120,
            'notes': [
              {'type': 1, 'time': 0, 'positionX': 0},
            ],
          },
        ],
      });
      expect(chart, isNull);
    });

    test('判分线 BPM 随时间段变化', () {
      final chart = RpeParser.tryParse(<String, dynamic>{
        'BPMList': [
          {'bpm': 120, 'startTime': [0, 0, 1]},
          {'bpm': 200, 'startTime': [4, 0, 1]},
        ],
        'judgeLineList': [
          {
            'notes': [
              {'type': 1, 'startTime': [5, 0, 1], 'positionX': 0},
            ],
          },
        ],
      });
      expect(chart, isNotNull);
      expect(chart!.judgeLines.first.bpm, 200);
    });
  });

  group('ChartPackage（不依赖 zip 的 JSON 分支）', () {
    test('官方 JSON 谱面可直接构造', () {
      final json = jsonDecode(
        '{"formatVersion":3,"offset":0,"judgeLineList":['
        '{"bpm":120,"notes":[{"type":1,"time":0,"positionX":0}]}]}',
      ) as Map<String, dynamic>;
      final chart = PhigrosChart.fromJson(json);
      expect(chart.noteCount, 1);
    });
  });
}
