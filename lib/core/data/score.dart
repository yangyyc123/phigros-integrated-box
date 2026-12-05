import 'dart:math' as math;

import 'song.dart';

/// 成绩评级。
enum ScoreStatus {
  phi('φ'),
  fc('FC'),
  v('V'),
  s('S'),
  a('A'),
  b('B'),
  c('C'),
  f('F');

  const ScoreStatus(this.label);

  final String label;
}

/// 单条谱面成绩。
class Score {
  const Score({
    required this.songId,
    required this.difficulty,
    required this.score,
    required this.accuracy,
    this.fullCombo = false,
  });

  /// 存档中的原始曲目 id，可能带版本后缀（如 `MARENOL.LeaF.0`）。
  final String songId;

  final Difficulty difficulty;

  /// 分数，0 ~ 1000000。
  final int score;

  /// 准确率，0 ~ 100。
  final double accuracy;

  /// 是否 Full Combo。
  final bool fullCombo;

  /// 是否收歌（φ / All Perfect）。
  bool get isAllPerfect => accuracy >= 100 && score >= 1000000;

  /// 根据分数与准确率推断评级。
  ScoreStatus get status {
    if (accuracy >= 100) {
      return score >= 1000000 ? ScoreStatus.phi : ScoreStatus.fc;
    }
    if (fullCombo) return ScoreStatus.fc;
    if (score >= 960000) return ScoreStatus.v;
    if (score >= 920000) return ScoreStatus.s;
    if (score >= 880000) return ScoreStatus.a;
    if (score >= 820000) return ScoreStatus.b;
    if (score >= 700000) return ScoreStatus.c;
    return ScoreStatus.f;
  }

  /// 单曲 rks：`((acc - 55) / 45)² × 定数`，acc < 70 时为 0。
  double rksWith(double chartConstant) {
    if (accuracy < 70) return 0;
    final factor = (accuracy - 55) / 45;
    return factor * factor * chartConstant;
  }

  Score copyWith({int? score, double? accuracy, bool? fullCombo}) {
    return Score(
      songId: songId,
      difficulty: difficulty,
      score: score ?? this.score,
      accuracy: accuracy ?? this.accuracy,
      fullCombo: fullCombo ?? this.fullCombo,
    );
  }

  @override
  String toString() =>
      'Score($songId ${difficulty.label} $score ${accuracy.toStringAsFixed(4)}%)';
}

/// 达到目标单曲 rks 所需的最低 ACC。
double expectedAccuracy(double chartConstant, double targetRks) {
  if (chartConstant <= 0) return 0;
  return math.sqrt(targetRks / chartConstant) * 45 + 55;
}
