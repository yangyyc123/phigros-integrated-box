import 'dart:math' as math;

import 'chart.dart';

/// 解析 Re:PhiEdit（RPE）格式的谱面 JSON，转换为内部 [PhigrosChart]。
///
/// 与官方谱面格式的差异：
/// - 时间使用 `[beat, numerator, denominator]` 拍坐标；
/// - 音符类型编号不同：RPE 1=Tap、2=Hold、3=Flick、4=Drag；
/// - `positionX` 以 675 为半宽（官方为 ±1 左右）。
class RpeParser {
  RpeParser._();

  /// 判断 JSON 是否更像 RPE 谱面。
  static bool looksLikeRpe(Map<String, dynamic> json) {
    if (json['BPMList'] is List) return true;
    final lines = json['judgeLineList'];
    if (lines is List) {
      for (final line in lines) {
        if (line is! Map) continue;
        final notes = line['notes'];
        if (notes is List) {
          for (final note in notes) {
            if (note is Map && note.containsKey('startTime')) return true;
          }
        }
      }
    }
    return false;
  }

  /// 尝试解析；不是 RPE 谱面时返回 null。
  static PhigrosChart? tryParse(Map<String, dynamic> json) {
    if (!looksLikeRpe(json)) return null;

    final bpmList = json['BPMList'];
    final bpmPoints = <(double beat, double bpm)>[];
    if (bpmList is List) {
      for (final item in bpmList) {
        if (item is! Map) continue;
        final bpm = (item['bpm'] as num?)?.toDouble() ?? 120;
        if (bpm <= 0) continue;
        bpmPoints.add((_beatOf(item['startTime']), bpm));
      }
    }
    bpmPoints.sort((a, b) => a.$1.compareTo(b.$1));

    double bpmAt(double beat) {
      var current = 120.0;
      for (final point in bpmPoints) {
        if (point.$1 <= beat) {
          current = point.$2;
        } else {
          break;
        }
      }
      return current;
    }

    final lines = <JudgeLine>[];
    final rawLines = json['judgeLineList'];
    if (rawLines is List) {
      for (final item in rawLines) {
        if (item is! Map<String, dynamic>) continue;
        final notes = <ChartNote>[];
        final rawNotes = item['notes'];
        if (rawNotes is List) {
          for (final raw in rawNotes) {
            if (raw is! Map) continue;
            final typeCode = (raw['type'] as num?)?.toInt() ?? 1;
            final startBeat = _beatOf(raw['startTime']);
            final endBeat = raw['endTime'] != null
                ? _beatOf(raw['endTime'])
                : startBeat;
            final holdBeats = math.max(0.0, endBeat - startBeat);
            notes.add(
              ChartNote(
                type: _rpeType(typeCode),
                time: (startBeat * 32).round(),
                positionX:
                    ((raw['positionX'] as num?)?.toDouble() ?? 0) / 675.0,
                holdTime: (holdBeats * 32).round(),
                speed: (raw['speed'] as num?)?.toDouble() ?? 1,
                above: ((raw['above'] as num?)?.toInt() ?? 1) != 0,
              ),
            );
          }
        }
        notes.sort((a, b) => a.time.compareTo(b.time));
        final lineBpm =
            bpmAt(notes.isEmpty ? 0 : notes.first.time / 32);
        lines.add(
          JudgeLine(
            bpm: lineBpm,
            notes: List.unmodifiable(notes),
            noteCount: notes.length,
            zOrder: (item['zOrder'] as num?)?.toInt() ?? 0,
            moveEvents: _rpeEvents(item['judgeLineMoveEvents'], normalized: true),
            rotateEvents: _rpeEvents(item['judgeLineRotateEvents']),
            alphaEvents: _rpeEvents(item['judgeLineDisappearEvents']),
            speedEvents: _rpeEvents(item['judgeLineSpeedEvents']),
          ),
        );
      }
    }

    final meta = json['META'];
    final metaMap = meta is Map ? meta : const <String, dynamic>{};
    return PhigrosChart(
      formatVersion: 3,
      offset: (metaMap['offset'] as num?)?.toDouble() ?? 0,
      judgeLines: List.unmodifiable(lines),
      title: metaMap['name'] as String?,
      composer: metaMap['composer'] as String?,
      difficulty: metaMap['level'] as String?,
      charter: metaMap['charter'] as String?,
    );
  }

  /// RPE 拍坐标：[beat, numerator, denominator] 或纯数字。
  static double _beatOf(Object? value) {
    if (value is List && value.isNotEmpty) {
      final beat = (value[0] as num?)?.toDouble() ?? 0;
      if (value.length >= 3) {
        final numerator = (value[1] as num?)?.toDouble() ?? 0;
        final denominator = (value[2] as num?)?.toDouble() ?? 1;
        if (denominator != 0) return beat + numerator / denominator;
      }
      return beat;
    }
    if (value is num) return value.toDouble();
    return 0;
  }

  /// 解析 RPE 事件；[normalized] 为 true 时把 675 单位换算为 0..1 屏幕比例。
  static List<ChartEvent> _rpeEvents(
    Object? raw, {
    bool normalized = false,
  }) {
    if (raw is! List) return const [];
    double conv(double value) =>
        normalized ? (value / 675.0 + 1) / 2 : value;
    final events = <ChartEvent>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final startBeat = _beatOf(item['startTime']);
      final endBeat =
          item['endTime'] != null ? _beatOf(item['endTime']) : startBeat;
      events.add(
        ChartEvent(
          startTime: startBeat * 32,
          endTime: endBeat * 32,
          start: conv((item['start'] as num?)?.toDouble() ?? 0),
          end: conv((item['end'] as num?)?.toDouble() ?? 0),
          start2: item['start2'] == null
              ? null
              : conv((item['start2'] as num?)?.toDouble() ?? 0),
          end2: item['end2'] == null
              ? null
              : conv((item['end2'] as num?)?.toDouble() ?? 0),
          easing: (item['easingType'] as num?)?.toInt() ?? 1,
        ),
      );
    }
    events.sort((a, b) => a.startTime.compareTo(b.startTime));
    return List.unmodifiable(events);
  }

  /// RPE 类型编号 → 内部类型：1=Tap、2=Hold、3=Flick、4=Drag。
  static NoteType _rpeType(int code) {
    switch (code) {
      case 2:
        return NoteType.hold;
      case 3:
        return NoteType.flick;
      case 4:
        return NoteType.drag;
      default:
        return NoteType.tap;
    }
  }
}
