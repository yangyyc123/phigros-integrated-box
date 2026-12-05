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
  });

  final NoteType type;

  /// 判定时刻，单位 T（1 T = 1.875 / bpm 秒）。
  final int time;

  /// 距离判定线中心的水平位置，单位 X。
  final double positionX;

  /// 长按时间，单位 T。
  final int holdTime;

  /// 速度倍率。
  final double speed;

  factory ChartNote.fromJson(Map<String, dynamic> json) {
    return ChartNote(
      type: NoteType.fromCode((json['type'] as num?)?.toInt() ?? 1),
      time: (json['time'] as num?)?.toInt() ?? 0,
      positionX: (json['positionX'] as num?)?.toDouble() ?? 0,
      holdTime: (json['holdTime'] as num?)?.toInt() ?? 0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1,
    );
  }
}

/// 一条判定线。
class JudgeLine {
  const JudgeLine({
    required this.bpm,
    required this.notes,
    required this.noteCount,
    this.disappearEvents = const [],
    this.moveEvents = const [],
    this.rotateEvents = const [],
    this.speedEvents = const [],
  });

  final double bpm;
  final List<ChartNote> notes;

  /// 判定线上面的音符数量（用于统计展示）。
  final int noteCount;

  final List<Map<String, dynamic>> disappearEvents;
  final List<Map<String, dynamic>> moveEvents;
  final List<Map<String, dynamic>> rotateEvents;
  final List<Map<String, dynamic>> speedEvents;

  factory JudgeLine.fromJson(Map<String, dynamic> json) {
    final bpm = (json['bpm'] as num?)?.toDouble() ?? 120;

    final notes = <ChartNote>[];
    // 兼容旧版（notesAbove / notesBelow）与新版（notes）谱面格式。
    for (final key in const ['notes', 'notesAbove', 'notesBelow']) {
      final list = json[key];
      if (list is List) {
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            notes.add(ChartNote.fromJson(item));
          }
        }
      }
    }
    notes.sort((a, b) => a.time.compareTo(b.time));

    List<Map<String, dynamic>> eventsOf(List<String> keys) {
      for (final key in keys) {
        final list = json[key];
        if (list is List) {
          return list.whereType<Map<String, dynamic>>().toList(growable: false);
        }
      }
      return const [];
    }

    return JudgeLine(
      bpm: bpm,
      notes: List.unmodifiable(notes),
      noteCount: notes.length,
      disappearEvents: eventsOf(const [
        'judgeLineDisappearEvents',
        'judgeLineDisappearEvents',
      ]),
      moveEvents: eventsOf(const [
        'judgeLineMoveEvents',
        'judgeLineMoveEvents',
      ]),
      rotateEvents: eventsOf(const [
        'judgeLineRotateEvents',
        'judgeLineRotateEvents',
      ]),
      speedEvents: eventsOf(const ['speedEvents']),
    );
  }

  /// 该判定线最后落下的音符时刻（单位 T）。
  int get lastTime => notes.isEmpty ? 0 : notes.last.time;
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
