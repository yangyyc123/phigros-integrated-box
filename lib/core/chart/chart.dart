import 'dart:math' as math;

/// 谱面音符类型。
enum NoteType {
  tap(1, 'Tap'),
  drag(2, 'Drag'),
  hold(3, 'Hold'),
  flick(4, 'Flick');

  const NoteType(this.code, this.label);

  final int code;
  final String label;

  static NoteType fromCode(int code) => NoteType.values.firstWhere(
        (t) => t.code == code,
        orElse: () => NoteType.tap,
      );
}

/// 谱面中的单个音符。
class ChartNote {
  const ChartNote({
    required this.type,
    required this.time,
    required this.positionX,
    this.holdTime = 0,
    this.speed = 1,
    this.above = true,
  });

  final NoteType type;

  /// 判定时刻，单位 T（1 T = 1.875 / bpm 秒）。
  final int time;

  /// 距离判定线中心的水平位置，单位 X（±1 为屏幕边缘）。
  final double positionX;

  /// 长按时间，单位 T。
  final int holdTime;

  /// 速度倍率。
  final double speed;

  /// 是否位于判定线上方（true 上方，false 下方）。
  final bool above;

  factory ChartNote.fromJson(Map<String, dynamic> json, {bool? above}) {
    return ChartNote(
      type: NoteType.fromCode((json['type'] as num?)?.toInt() ?? 1),
      time: (json['time'] as num?)?.toInt() ?? 0,
      positionX: (json['positionX'] as num?)?.toDouble() ?? 0,
      holdTime: (json['holdTime'] as num?)?.toInt() ?? 0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1,
      above: above ?? _boolOf(json['above']) ?? true,
    );
  }

  static bool? _boolOf(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return null;
  }
}

/// 判定线事件（移动 / 旋转 / 透明度 / 速度）。
///
/// 时间单位为 T；移动事件的 [start2]/[end2] 表示纵向（Y）分量。
class ChartEvent {
  const ChartEvent({
    required this.startTime,
    required this.endTime,
    required this.start,
    required this.end,
    this.start2,
    this.end2,
    this.easing = 1,
  });

  final double startTime;
  final double endTime;
  final double start;
  final double end;
  final double? start2;
  final double? end2;
  final int easing;

  /// 在时间 [t]（T）处的值；[vertical] 为 true 时取 Y 分量。
  double valueAt(double t, {bool vertical = false}) {
    final from = vertical ? (start2 ?? 0.0) : start;
    final to = vertical ? (end2 ?? 0.0) : end;
    if (t <= startTime) return from;
    if (t >= endTime) return to;
    final span = endTime - startTime;
    if (span <= 0) return to;
    final progress = ((t - startTime) / span).clamp(0.0, 1.0);
    return from + (to - from) * easeValue(easing, progress);
  }
}

/// Phigros / RPE 缓动：1 线性，2–28 为标准缓动曲线。
double easeValue(int easing, double t) {
  switch (easing) {
    case 2:
      return 1 - math.cos(t * math.pi / 2); // sineIn
    case 3:
      return math.sin(t * math.pi / 2); // sineOut
    case 4:
      return -(math.cos(math.pi * t) - 1) / 2; // sineInOut
    case 5:
      return t * t; // quadIn
    case 6:
      return 1 - (1 - t) * (1 - t); // quadOut
    case 7:
      return t < 0.5 ? 2 * t * t : 1 - math.pow(-2 * t + 2, 2) / 2; // quadInOut
    case 8:
      return t * t * t; // cubicIn
    case 9:
      return 1 - math.pow(1 - t, 3).toDouble(); // cubicOut
    case 10:
      return t < 0.5
          ? 4 * t * t * t
          : 1 - math.pow(-2 * t + 2, 3) / 2; // cubicInOut
    case 11:
      return t * t * t * t; // quartIn
    case 12:
      return 1 - math.pow(1 - t, 4).toDouble(); // quartOut
    case 13:
      return t < 0.5
          ? 8 * t * t * t * t
          : 1 - math.pow(-2 * t + 2, 4) / 2; // quartInOut
    case 14:
      return t * t * t * t * t; // quintIn
    case 15:
      return 1 - math.pow(1 - t, 5).toDouble(); // quintOut
    case 16:
      return t < 0.5
          ? 16 * t * t * t * t * t
          : 1 - math.pow(-2 * t + 2, 5) / 2; // quintInOut
    case 17:
      return t == 0 ? 0 : math.pow(2, 10 * t - 10).toDouble(); // expoIn
    case 18:
      return t == 1 ? 1 : 1 - math.pow(2, -10 * t).toDouble(); // expoOut
    case 19:
      if (t == 0) return 0;
      if (t == 1) return 1;
      return t < 0.5
          ? math.pow(2, 20 * t - 10) / 2
          : (2 - math.pow(2, -20 * t + 10)) / 2; // expoInOut
    case 20:
      return 1 - math.sqrt(1 - t * t); // circIn
    case 21:
      return math.sqrt(1 - math.pow(t - 1, 2).toDouble()); // circOut
    case 22:
      return t < 0.5
          ? (1 - math.sqrt(1 - math.pow(2 * t, 2))) / 2
          : (math.sqrt(1 - math.pow(-2 * t + 2, 2)) + 1) / 2; // circInOut
    case 23:
      const c1 = 1.70158;
      return (c1 + 1) * t * t * t - c1 * t * t; // backIn
    case 24:
      const c1 = 1.70158;
      final p = t - 1;
      return 1 + (c1 + 1) * p * p * p + c1 * p * p; // backOut
    case 25:
      const c1 = 1.70158;
      const c2 = c1 * 1.525;
      return t < 0.5
          ? (math.pow(2 * t, 2) * ((c2 + 1) * 2 * t - c2)) / 2
          : (math.pow(2 * t - 2, 2) * ((c2 + 1) * (t * 2 - 2) + c2) + 2) / 2; // backInOut
    case 26:
      const c4 = 2 * math.pi / 3;
      return t == 0
          ? 0
          : t == 1
              ? 1
              : -math.pow(2, 10 * t - 10) * math.sin((t * 10 - 10.75) * c4); // elasticIn
    case 27:
      const c4 = 2 * math.pi / 3;
      return t == 0
          ? 0
          : t == 1
              ? 1
              : math.pow(2, -10 * t) * math.sin((t * 10 - 0.75) * c4) + 1; // elasticOut
    case 28:
      const c5 = 2 * math.pi / 4.5;
      return t == 0
          ? 0
          : t == 1
              ? 1
              : t < 0.5
                  ? -(math.pow(2, 20 * t - 10) * math.sin((20 * t - 11.125) * c5)) / 2
                  : (math.pow(2, -20 * t + 10) *
                          math.sin((20 * t - 11.125) * c5)) /
                          2 +
                      1; // elasticInOut
    default:
      return t;
  }
}

/// 一条判定线。
class JudgeLine {
  const JudgeLine({
    required this.bpm,
    required this.notes,
    required this.noteCount,
    this.zOrder = 0,
    this.moveEvents = const [],
    this.rotateEvents = const [],
    this.alphaEvents = const [],
    this.speedEvents = const [],
  });

  final double bpm;
  final List<ChartNote> notes;

  /// 判定线上面的音符数量（用于统计展示）。
  final int noteCount;

  /// 绘制层级（小的先画，大的在上层）。
  final int zOrder;

  final List<ChartEvent> moveEvents;
  final List<ChartEvent> rotateEvents;
  final List<ChartEvent> alphaEvents;
  final List<ChartEvent> speedEvents;

  factory JudgeLine.fromJson(Map<String, dynamic> json) {
    final bpm = (json['bpm'] as num?)?.toDouble() ?? 120;

    final notes = <ChartNote>[];
    // 兼容旧版（notesAbove / notesBelow）与新版（notes）谱面格式。
    for (final key in const ['notes', 'notesAbove', 'notesBelow']) {
      final list = json[key];
      if (list is List) {
        final aboveOverride = key == 'notesAbove'
            ? true
            : key == 'notesBelow'
                ? false
                : null;
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            notes.add(ChartNote.fromJson(item, above: aboveOverride));
          }
        }
      }
    }
    notes.sort((a, b) => a.time.compareTo(b.time));

    return JudgeLine(
      bpm: bpm,
      notes: List.unmodifiable(notes),
      noteCount: notes.length,
      zOrder: (json['zOrder'] as num?)?.toInt() ?? 0,
      moveEvents: parseOfficialEvents(json['judgeLineMoveEvents']),
      rotateEvents: parseOfficialEvents(json['judgeLineRotateEvents']),
      alphaEvents: parseOfficialEvents(json['judgeLineDisappearEvents']),
      speedEvents: parseOfficialEvents(json['speedEvents']),
    );
  }

  /// 该判定线最后落下的音符时刻（单位 T）。
  int get lastTime => notes.isEmpty ? 0 : notes.last.time;

  /// 解析官方格式事件：`startTime: [ease, t]`，`start`/`end` 为数值。
  static List<ChartEvent> parseOfficialEvents(Object? raw) {
    if (raw is! List) return const [];
    final events = <ChartEvent>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final (ease, startTime) = _officialTime(item['startTime']);
      final (_, endTime) = _officialTime(item['endTime']);
      events.add(
        ChartEvent(
          startTime: startTime,
          endTime: endTime,
          start: (item['start'] as num?)?.toDouble() ?? 0,
          end: (item['end'] as num?)?.toDouble() ?? 0,
          start2: (item['start2'] as num?)?.toDouble(),
          end2: (item['end2'] as num?)?.toDouble(),
          easing: ease,
        ),
      );
    }
    events.sort((a, b) => a.startTime.compareTo(b.startTime));
    return List.unmodifiable(events);
  }

  static (int, double) _officialTime(Object? value) {
    if (value is List && value.isNotEmpty) {
      final ease = (value[0] as num?)?.toInt() ?? 1;
      final time = value.length > 1 ? (value[1] as num?)?.toDouble() ?? 0 : 0.0;
      return (ease, time);
    }
    if (value is num) return (1, value.toDouble());
    return (1, 0);
  }
}

/// Phigros 谱面。
class PhigrosChart {
  const PhigrosChart({
    required this.formatVersion,
    required this.offset,
    required this.judgeLines,
    this.title,
    this.composer,
    this.difficulty,
    this.charter,
  });

  final int formatVersion;
  final double offset;
  final List<JudgeLine> judgeLines;

  final String? title;
  final String? composer;
  final String? difficulty;
  final String? charter;

  factory PhigrosChart.fromJson(Map<String, dynamic> json) {
    final lines = <JudgeLine>[];
    final rawLines = json['judgeLineList'];
    if (rawLines is List) {
      for (final item in rawLines) {
        if (item is Map<String, dynamic>) {
          lines.add(JudgeLine.fromJson(item));
        }
      }
    }

    final meta = json['chartInfo'];
    return PhigrosChart(
      formatVersion: (json['formatVersion'] as num?)?.toInt() ?? 3,
      offset: (json['offset'] as num?)?.toDouble() ?? 0,
      judgeLines: List.unmodifiable(lines),
      title: meta is Map ? meta['title'] as String? : null,
      composer: meta is Map ? meta['composer'] as String? : null,
      difficulty: meta is Map ? meta['difficulty'] as String? : null,
      charter: meta is Map ? meta['charter'] as String? : null,
    );
  }

  /// 全部判定线上的音符。
  List<ChartNote> get allNotes =>
      judgeLines.expand((line) => line.notes).toList(growable: false);

  int get noteCount => judgeLines.fold(0, (sum, line) => sum + line.noteCount);

  int get judgeLineCount => judgeLines.length;

  /// 按类型统计音符数量。
  Map<NoteType, int> get noteTypeCounts {
    final counts = <NoteType, int>{};
    for (final note in allNotes) {
      counts[note.type] = (counts[note.type] ?? 0) + 1;
    }
    return counts;
  }

  /// 谱面总时长（秒），按各判定线的 bpm 与最后音符时间估算。
  double get durationSeconds {
    var maxSeconds = 0.0;
    for (final line in judgeLines) {
      final seconds = line.lastTime * 1.875 / line.bpm;
      if (seconds > maxSeconds) maxSeconds = seconds;
    }
    return maxSeconds + offset;
  }

  /// BPM 范围（用于展示）。
  (double min, double max) get bpmRange {
    if (judgeLines.isEmpty) return (0, 0);
    var minBpm = double.infinity;
    var maxBpm = 0.0;
    for (final line in judgeLines) {
      minBpm = math.min(minBpm, line.bpm);
      maxBpm = math.max(maxBpm, line.bpm);
    }
    return (minBpm, maxBpm);
  }
}
