/// Phira 在线谱库中的一张谱面（对应 `/chart` 接口的 ChartView）。
class PhiraChart {
  const PhiraChart({
    required this.id,
    required this.name,
    required this.level,
    required this.difficulty,
    required this.charter,
    required this.composer,
    required this.illustrator,
    required this.description,
    required this.ranked,
    required this.reviewed,
    required this.stable,
    required this.stableRequest,
    required this.hidden,
    required this.illustration,
    required this.preview,
    required this.file,
    required this.uploader,
    required this.tags,
    required this.rating,
    required this.ratingCount,
    required this.created,
    required this.updated,
    required this.chartUpdated,
  });

  final int id;
  final String name;

  /// 形如 `IN Lv.12` / `AT Lv.16`。
  final String level;

  /// 定数（谱面 difficulty 数值）。
  final double difficulty;
  final String charter;
  final String composer;
  final String illustrator;
  final String? description;

  final bool ranked;
  final bool reviewed;
  final bool stable;
  final bool stableRequest;
  final bool hidden;

  /// 曲绘 URL。
  final String illustration;

  /// 预览音频 URL。
  final String preview;

  /// 谱面文件（PEZ/zip）URL。
  final String file;

  final int uploader;
  final List<String> tags;
  final double? rating;
  final int ratingCount;
  final DateTime? created;
  final DateTime? updated;
  final DateTime? chartUpdated;

  bool get isStable => stable;

  /// 状态标签：已上架 / 审核中 / 未上架。
  String get statusLabel {
    if (ranked) return '已上架';
    if (reviewed) return '已审核';
    return '未上架';
  }

  factory PhiraChart.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(Object? value) =>
        value is String ? DateTime.tryParse(value) : null;

    return PhiraChart(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      level: json['level'] as String? ?? '',
      difficulty: (json['difficulty'] as num?)?.toDouble() ?? 0,
      charter: json['charter'] as String? ?? '',
      composer: json['composer'] as String? ?? '',
      illustrator: json['illustrator'] as String? ?? '',
      description: json['description'] as String?,
      ranked: json['ranked'] as bool? ?? false,
      reviewed: json['reviewed'] as bool? ?? false,
      stable: json['stable'] as bool? ?? false,
      stableRequest: json['stableRequest'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      illustration: json['illustration'] as String? ?? '',
      preview: json['preview'] as String? ?? '',
      file: json['file'] as String? ?? '',
      uploader: (json['uploader'] as num?)?.toInt() ?? 0,
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
      rating: (json['rating'] as num?)?.toDouble(),
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      created: parseDate(json['created']),
      updated: parseDate(json['updated']),
      chartUpdated: parseDate(json['chartUpdated']),
    );
  }
}

/// 一页谱面列表。
class PhiraChartPage {
  const PhiraChartPage({required this.count, required this.charts});

  /// 匹配总数。
  final int count;
  final List<PhiraChart> charts;
}

/// 谱面类型筛选（`/chart?type=`）。
enum PhiraChartType {
  ranked(0, '已上架'),
  special(1, '特殊'),
  unstable(2, '未上架'),
  any(3, '全部');

  const PhiraChartType(this.value, this.label);

  final int value;
  final String label;
}
