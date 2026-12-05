import '../data/score.dart';
import '../data/song.dart';
import '../data/song_database.dart';

/// 一条参与 rks 计算的成绩（已绑定曲目与定数）。
class RankedScore {
  const RankedScore({
    required this.score,
    required this.song,
    required this.chartConstant,
  });

  final Score score;
  final Song song;
  final double chartConstant;

  double get rks => score.rksWith(chartConstant);

  bool get isPhi => score.isAllPerfect;

  @override
  String toString() =>
      '${song.name} ${score.difficulty.label} rks=${rks.toStringAsFixed(2)}';
}

/// rks 计算结果（适配 3.11.0 及之后的 B27 + P3 规则）。
///
/// - `top27`：单曲 rks 最高的 27 条成绩（不足 27 条时取全部）。
/// - `phi3`：按 rks 降序排列后前 3 条 φ 成绩。
/// - 总 rks =（top27 之和 + phi3 之和）/ 30，允许 φ 成绩重复计入。
class RksResult {
  const RksResult({
    required this.ranked,
    required this.top27,
    required this.phi3,
    required this.unmatched,
  });

  /// 全部参与计算的成绩，按单曲 rks 降序。
  final List<RankedScore> ranked;

  final List<RankedScore> top27;

  final List<RankedScore> phi3;

  /// 无法在定数表中找到曲目/难度的成绩（通常是新曲数据缺失）。
  final List<Score> unmatched;

  double get rks {
    var total = 0.0;
    for (final entry in top27) {
      total += entry.rks;
    }
    for (final entry in phi3) {
      total += entry.rks;
    }
    return total / 30;
  }

  /// 用于展示的 B27 列表：前 27 名，φ 成绩会以 φ 标记出现。
  List<RankedScore> get displayList => [top27, phi3].expand((e) => e).toList();

  double get averageAcc {
    if (ranked.isEmpty) return 0;
    final sum = ranked.fold<double>(0, (s, e) => s + e.score.accuracy);
    return sum / ranked.length;
  }
}

/// 计算 rks。
///
/// 同一首曲目的不同难度视为不同成绩，分别参与排名。
RksResult calculateRks(Iterable<Score> scores, SongDatabase database) {
  final ranked = <RankedScore>[];
  final unmatched = <Score>[];

  for (final score in scores) {
    final song = database.find(score.songId);
    final constant = song?.constantOf(score.difficulty);
    if (song == null || constant == null) {
      unmatched.add(score);
      continue;
    }
    ranked.add(RankedScore(score: score, song: song, chartConstant: constant));
  }

  ranked.sort((a, b) => b.rks.compareTo(a.rks));

  final top27 = List<RankedScore>.unmodifiable(ranked.take(27));
  final phi3 = List<RankedScore>.unmodifiable(
    ranked.where((entry) => entry.isPhi).take(3),
  );

  return RksResult(
    ranked: List.unmodifiable(ranked),
    top27: top27,
    phi3: phi3,
    unmatched: List.unmodifiable(unmatched),
  );
}

/// 计算单曲 rks（供计算器使用）。
double singleRks(double chartConstant, double accuracy) =>
    accuracy < 70 ? 0 : (((accuracy - 55) / 45) * ((accuracy - 55) / 45)) * chartConstant;

/// 计算 rks 提升 0.01 需要的最低 ACC（用于推分建议）。
double accuracyNeededForRks(double chartConstant, double targetRks) =>
    expectedAccuracy(chartConstant, targetRks);

/// 根据难度与定数范围筛曲（定数表页面用）。
List<Song> filterByConstant(
  SongDatabase database,
  Difficulty difficulty,
  double min,
  double max,
) {
  return database.songs
      .where((song) {
        final constant = song.constantOf(difficulty);
        return constant != null && constant >= min && constant <= max;
      })
      .toList(growable: false);
}
