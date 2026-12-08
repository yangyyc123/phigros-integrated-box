import 'dart:math' as math;

import '../data/score.dart';
import '../data/song.dart';
import '../data/song_database.dart';
import '../rks/rks_calculator.dart';

/// 一个评价维度。
class EvaluationDimension {
  const EvaluationDimension({
    required this.id,
    required this.label,
    required this.score,
    required this.comment,
  });

  final String id;
  final String label;

  /// 0 ~ 100。
  final double score;

  /// 玩梗评语。
  final String comment;
}

/// 评分结果。
class EvaluationResult {
  const EvaluationResult({
    required this.totalScore,
    required this.title,
    required this.summary,
    required this.dimensions,
    required this.stats,
    required this.highlights,
  });

  /// 总分 0 ~ 100。
  final double totalScore;

  /// 称号（玩梗）。
  final String title;

  /// 总评。
  final String summary;

  final List<EvaluationDimension> dimensions;

  /// 数据摘要（键为展示名）。
  final Map<String, String> stats;

  /// 亮点 / 槽点。
  final List<String> highlights;
}

/// Phigros 存档评价器：基于成绩、歌曲解锁、金币、设置与个人信息打分。
class Evaluator {
  Evaluator._();

  static EvaluationResult evaluate({
    required List<Score> scores,
    required Map<String, String> otherEntries,
    required SongDatabase database,
    required RksResult rks,
  }) {
    final playedSongIds = <String>{};
    final accs = <double>[];
    final difficulties = <Difficulty, int>{
      for (final d in Difficulty.values) d: 0,
    };
    var phiCount = 0;
    var fcCount = 0;
    var highestClearedConstant = 0.0;
    var highestPlayedConstant = 0.0;

    for (final score in scores) {
      final song = database.find(score.songId);
      final constant = song?.constantOf(score.difficulty);
      if (song != null) playedSongIds.add(song.id);
      accs.add(score.accuracy);
      difficulties[score.difficulty] = (difficulties[score.difficulty] ?? 0) + 1;
      if (score.isAllPerfect) phiCount++;
      if (score.fullCombo || score.isAllPerfect) fcCount++;
      if (constant != null) {
        highestPlayedConstant = math.max(highestPlayedConstant, constant);
        if (score.score >= 960000) {
          highestClearedConstant = math.max(highestClearedConstant, constant);
        }
      }
    }

    final totalSongs = math.max(database.length, 1);
    final avgAcc = accs.isEmpty
        ? 0.0
        : accs.reduce((a, b) => a + b) / accs.length;
    final stdAcc = accs.isEmpty
        ? 0.0
        : math.sqrt(
            accs
                    .map((a) => (a - avgAcc) * (a - avgAcc))
                    .reduce((a, b) => a + b) /
                accs.length,
          );

    // 金币：NumOfMoney0~4。
    var money = 0;
    for (var i = 0; i < 5; i++) {
      final raw = otherEntries['NumOfMoney$i'];
      if (raw != null) money += int.tryParse(raw) ?? 0;
    }

    // 歌曲解锁 key。
    var unlockedKeys = 0;
    for (final key in otherEntries.keys) {
      if (key.startsWith('0key')) unlockedKeys++;
    }

    final settings = _readSettings(otherEntries);
    final user = _readUser(otherEntries);

    final ability = _clamp(rks.rks / 17.0 * 100);
    final accuracy = _clamp((avgAcc - 70) / 30 * 100);
    final depth = _clamp(playedSongIds.length / totalSongs * 100);
    final challenge =
        _clamp((highestClearedConstant - 8) / 9 * 100);
    final collection = _clamp(phiCount / math.max(playedSongIds.length, 1) * 100 + phiCount * 0.8);
    final grind = _clamp(scores.length / (totalSongs * 2) * 100);
    final consistency = _clamp(100 - stdAcc * 4);
    final detail = _clamp(settings.score);

    final dimensions = <EvaluationDimension>[
      EvaluationDimension(
        id: 'ability',
        label: '综合实力',
        score: ability,
        comment: _abilityComment(ability, rks.rks),
      ),
      EvaluationDimension(
        id: 'accuracy',
        label: '准度',
        score: accuracy,
        comment: _accuracyComment(accuracy, avgAcc),
      ),
      EvaluationDimension(
        id: 'depth',
        label: '曲池深度',
        score: depth,
        comment: _depthComment(depth, playedSongIds.length, totalSongs),
      ),
      EvaluationDimension(
        id: 'challenge',
        label: '攻坚能力',
        score: challenge,
        comment: _challengeComment(challenge, highestClearedConstant),
      ),
      EvaluationDimension(
        id: 'collection',
        label: '收歌能力',
        score: collection,
        comment: _collectionComment(collection, phiCount, fcCount),
      ),
      EvaluationDimension(
        id: 'grind',
        label: '肝度',
        score: grind,
        comment: _grindComment(grind, scores.length, money),
      ),
      EvaluationDimension(
        id: 'consistency',
        label: '稳定性',
        score: consistency,
        comment: _consistencyComment(consistency, stdAcc),
      ),
      EvaluationDimension(
        id: 'detail',
        label: '细节控',
        score: detail,
        comment: _detailComment(detail, settings),
      ),
    ];

    final total = _clamp(
      ability * 0.25 +
          accuracy * 0.18 +
          depth * 0.10 +
          challenge * 0.15 +
          collection * 0.12 +
          grind * 0.05 +
          consistency * 0.08 +
          detail * 0.07,
    );

    final title = _title(total);
    final summary = _summary(title, total, rks.rks, phiCount, playedSongIds.length);

    final highlights = _highlights(
      dimensions: dimensions,
      rks: rks,
      phiCount: phiCount,
      fcCount: fcCount,
      playedSongs: playedSongIds.length,
      totalSongs: totalSongs,
      user: user,
    );

    final stats = <String, String>{
      'rks': rks.rks.toStringAsFixed(2),
      'B27': '${rks.top27.length}',
      'φ': '$phiCount',
      'FC': '$fcCount',
      '成绩数': '${scores.length}',
      '曲目': '${playedSongIds.length}/$totalSongs',
      '平均 ACC': '${avgAcc.toStringAsFixed(2)}%',
      '最高通关定数': highestClearedConstant > 0
          ? highestClearedConstant.toStringAsFixed(1)
          : '—',
      '金币': '$money',
      '解锁曲目': '$unlockedKeys',
    };

    return EvaluationResult(
      totalScore: total,
      title: title,
      summary: summary,
      dimensions: dimensions,
      stats: stats,
      highlights: highlights,
    );
  }

  static double _clamp(num value) =>
      value.toDouble().clamp(0.0, 100.0).toDouble();

  // ------------------------------------------------------------ 设置解析

  static _SettingsSummary _readSettings(Map<String, String> entries) {
    final offset = double.tryParse(entries['offset'] ?? '') ?? 0;
    final noteScale = double.tryParse(entries['noteScale'] ?? '') ?? 1;
    final musicVolume = double.tryParse(entries['musicVolume'] ?? '') ?? 1;
    final bright = double.tryParse(entries['bright'] ?? '') ?? 1;
    final chordSupport = entries['chordSupport'] == '1';
    final fcApIndicator = entries['aPfCisOn'] == '1';

    var score = 0.0;
    if (offset.abs() > 0.01) score += 20;
    if ((noteScale - 1).abs() > 0.01) score += 20;
    if ((musicVolume - 1).abs() > 0.01) score += 15;
    if ((bright - 1).abs() > 0.01) score += 15;
    if (chordSupport) score += 15;
    if (fcApIndicator) score += 15;

    return _SettingsSummary(
      score: score,
      offset: offset,
      noteScale: noteScale,
      musicVolume: musicVolume,
      bright: bright,
      chordSupport: chordSupport,
      fcApIndicator: fcApIndicator,
    );
  }

  static _UserSummary _readUser(Map<String, String> entries) {
    return _UserSummary(
      selfIntro: entries['selfIntro'] ?? '',
      avatar: entries['UserIconKeyName'] ?? '',
      background: entries['UserIllustrationKeyName'] ?? '',
    );
  }

  // ------------------------------------------------------------ 文案

  static String _abilityComment(double score, double rks) {
    if (score >= 90) return 'rks ${rks.toStringAsFixed(2)}，这是什么神仙号，建议查一下是不是开了。';
    if (score >= 75) return 'rks ${rks.toStringAsFixed(2)}，稳坐高手区，B27 里全是硬货。';
    if (score >= 55) return 'rks ${rks.toStringAsFixed(2)}，中坚力量，再卷一卷就能摸到高手门槛。';
    if (score >= 35) return 'rks ${rks.toStringAsFixed(2)}，还在成长中，别急，先把准度拉起来。';
    return 'rks ${rks.toStringAsFixed(2)}，鉴定为萌新，别怕，谁不是从 EZ 开始的。';
  }

  static String _accuracyComment(double score, double avgAcc) {
    if (score >= 90) return '平均 ACC ${avgAcc.toStringAsFixed(2)}%，这准度，手是缝纫机吗？';
    if (score >= 70) return '平均 ACC ${avgAcc.toStringAsFixed(2)}%，很稳，S 评如喝水。';
    if (score >= 50) return '平均 ACC ${avgAcc.toStringAsFixed(2)}%，中规中矩，偶尔手滑。';
    if (score >= 30) return '平均 ACC ${avgAcc.toStringAsFixed(2)}%，准度还有很大提升空间。';
    return '平均 ACC ${avgAcc.toStringAsFixed(2)}%，手残勿扰（不是）。';
  }

  static String _depthComment(double score, int played, int total) {
    if (score >= 90) return '曲池 $played/$total，曲库被你翻了个底朝天。';
    if (score >= 70) return '曲池 $played/$total，主流曲目基本都摸过。';
    if (score >= 45) return '曲池 $played/$total，还在自己的舒适区里打转。';
    if (score >= 25) return '曲池 $played/$total，看来只挑喜欢的打。';
    return '曲池 $played/$total，这才是真正的“只玩过几首”。';
  }

  static String _challengeComment(double score, double constant) {
    if (constant <= 0) return '还没有 V 以上的通关记录，先定个小目标吧。';
    if (score >= 85) return '最高通关定数 ${constant.toStringAsFixed(1)}，AT 都敢碰，勇士。';
    if (score >= 65) return '最高通关定数 ${constant.toStringAsFixed(1)}，IN 难关已攻克。';
    if (score >= 40) return '最高通关定数 ${constant.toStringAsFixed(1)}，正在挑战高难度。';
    return '最高通关定数 ${constant.toStringAsFixed(1)}，稳扎稳打型选手。';
  }

  static String _collectionComment(double score, int phi, int fc) {
    if (score >= 85) return '$phi 个 φ、$fc 个 FC，收歌狂魔实锤。';
    if (score >= 60) return '$phi 个 φ、$fc 个 FC，AP 之路已经起步。';
    if (score >= 35) return '$phi 个 φ、$fc 个 FC，还在为第一个 φ 奋斗？';
    return '$phi 个 φ、$fc 个 FC，先把谱面打熟再说。';
  }

  static String _grindComment(double score, int count, int money) {
    if (score >= 80) return '$count 条成绩、$money 金币，肝帝本帝。';
    if (score >= 55) return '$count 条成绩、$money 金币，常驻玩家。';
    if (score >= 30) return '$count 条成绩、$money 金币，休闲玩家。';
    return '$count 条成绩、$money 金币，云玩家还是刚入坑？';
  }

  static String _consistencyComment(double score, double stdAcc) {
    if (score >= 80) return 'ACC 标准差 ${stdAcc.toStringAsFixed(2)}，稳如老狗。';
    if (score >= 55) return 'ACC 标准差 ${stdAcc.toStringAsFixed(2)}，有波动但能接受。';
    return 'ACC 标准差 ${stdAcc.toStringAsFixed(2)}，状态起伏比股市还大。';
  }

  static String _detailComment(double score, _SettingsSummary settings) {
    if (score >= 80) return 'offset、noteScale 都调过，细节控实锤。';
    if (settings.offset.abs() > 0.01) return '至少调过 offset，说明认真玩过。';
    if (settings.noteScale < 1) return '音符缩小流，视力保护协会感谢你。';
    return '设置全是默认值，主打一个随缘。';
  }

  static String _title(double total) {
    if (total >= 92) return '音游之神';
    if (total >= 82) return '收歌机器';
    if (total >= 70) return 'B27 卷王';
    if (total >= 58) return '实力派选手';
    if (total >= 45) return '稳定选手';
    if (total >= 30) return '入门练级中';
    return '音游萌新';
  }

  static String _summary(
    String title,
    double total,
    double rks,
    int phi,
    int played,
  ) {
    return '综合评分 ${total.toStringAsFixed(1)}，称号「$title」。'
        'rks ${rks.toStringAsFixed(2)}，φ 成绩 $phi 个，游玩曲目 $played 首。'
        '（评分基于存档数据自动生成，纯属娱乐，请勿当真。）';
  }

  static List<String> _highlights({
    required List<EvaluationDimension> dimensions,
    required RksResult rks,
    required int phiCount,
    required int fcCount,
    required int playedSongs,
    required int totalSongs,
    required _UserSummary user,
  }) {
    final sorted = [...dimensions]..sort((a, b) => b.score.compareTo(a.score));
    final best = sorted.first;
    final worst = sorted.last;
    final result = <String>[
      '最强项：${best.label}（${best.score.toStringAsFixed(0)} 分）',
      '最弱项：${worst.label}（${worst.score.toStringAsFixed(0)} 分）',
    ];
    if (phiCount == 0) {
      result.add('还没有任何 φ 成绩，推分之路从收第一首歌开始。');
    } else if (phiCount >= 20) {
      result.add('φ 成绩 $phiCount 个，收歌效率惊人。');
    }
    if (playedSongs < totalSongs ~/ 4) {
      result.add('曲池覆盖率不到 25%，建议多尝试新曲目。');
    }
    if (user.selfIntro.isEmpty) {
      result.add('没写个人签名，是个低调的人。');
    }
    if (rks.top27.isNotEmpty && rks.top27.first.rks >= 15) {
      result.add('B27 顶端已有 15.0+ 的曲目，实力不俗。');
    }
    return result;
  }
}

class _SettingsSummary {
  const _SettingsSummary({
    required this.score,
    required this.offset,
    required this.noteScale,
    required this.musicVolume,
    required this.bright,
    required this.chordSupport,
    required this.fcApIndicator,
  });

  final double score;
  final double offset;
  final double noteScale;
  final double musicVolume;
  final double bright;
  final bool chordSupport;
  final bool fcApIndicator;
}

class _UserSummary {
  const _UserSummary({
    required this.selfIntro,
    required this.avatar,
    required this.background,
  });

  final String selfIntro;
  final String avatar;
  final String background;
}
