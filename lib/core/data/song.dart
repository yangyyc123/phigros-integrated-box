/// 难度等级。AT 为隐藏难度，部分曲目没有。
enum Difficulty {
  ez('EZ'),
  hd('HD'),
  in_('IN'),
  at('AT');

  const Difficulty(this.label);

  /// 游戏内显示名称（EZ / HD / IN / AT）。
  final String label;

  static Difficulty? fromLabel(String label) {
    for (final d in Difficulty.values) {
      if (d.label == label.toUpperCase()) return d;
    }
    return null;
  }
}

/// 单首曲目的静态信息（名称、作者、各难度定数与谱师）。
class Song {
  const Song({
    required this.id,
    required this.name,
    required this.composer,
    required this.illustrator,
    required this.charters,
    required this.constants,
    this.chapter,
  });

  /// 定数表中的键，例如 `Glaciaxion.SunsetRay`。
  final String id;
  final String name;
  final String composer;
  final String illustrator;

  /// 各难度的谱师署名，缺失的难度为 null。
  final Map<Difficulty, String?> charters;

  /// 各难度的谱面定数，缺失的难度为 null。
  final Map<Difficulty, double?> constants;

  /// 所属章节名称，例如 `Chapter 5 霓虹灯牌`。
  final String? chapter;

  /// 是否拥有该难度。
  bool hasDifficulty(Difficulty difficulty) =>
      constants[difficulty] != null;

  /// 某难度的定数，没有该难度时返回 null。
  double? constantOf(Difficulty difficulty) => constants[difficulty];

  /// 拥有难度的列表（按 EZ → AT 顺序）。
  List<Difficulty> get availableDifficulties => Difficulty.values
      .where((d) => constants[d] != null)
      .toList(growable: false);

  factory Song.fromJson(Map<String, dynamic> json) {
    Map<Difficulty, double?> parseConstants(Map<String, dynamic>? raw) {
      final map = <Difficulty, double?>{};
      for (final d in Difficulty.values) {
        final value = raw?[d.label];
        if (value is num) {
          map[d] = value.toDouble();
        } else if (value is String && value.isNotEmpty) {
          map[d] = double.tryParse(value);
        } else {
          map[d] = null;
        }
      }
      return map;
    }

    Map<Difficulty, String?> parseCharters(Map<String, dynamic>? raw) {
      final map = <Difficulty, String?>{};
      for (final d in Difficulty.values) {
        final value = raw?[d.label];
        map[d] = (value is String && value.trim().isNotEmpty) ? value : null;
      }
      return map;
    }

    return Song(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      composer: json['composer'] as String? ?? '',
      illustrator: json['illustrator'] as String? ?? '',
      charters:
          parseCharters(json['charters'] as Map<String, dynamic>?),
      constants:
          parseConstants(json['constants'] as Map<String, dynamic>?),
      chapter: json['chapter'] as String?,
    );
  }
}
