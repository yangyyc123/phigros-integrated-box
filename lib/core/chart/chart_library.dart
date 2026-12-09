import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../chart/chart.dart';
import '../chart/rpe_parser.dart';

/// 本地已保存的谱面元信息。
class SavedChartInfo {
  const SavedChartInfo({
    required this.id,
    required this.title,
    required this.noteCount,
    required this.savedAt,
    this.composer,
    this.difficulty,
    this.charter,
    this.hasAudio = false,
    this.hasCover = false,
  });

  final String id;
  final String title;
  final int noteCount;
  final DateTime savedAt;
  final String? composer;
  final String? difficulty;
  final String? charter;
  final bool hasAudio;
  final bool hasCover;
}

/// 从本地库加载出的谱面（含可选的音频/曲绘路径）。
class LoadedChart {
  const LoadedChart({required this.chart, this.audioPath, this.coverPath});

  final PhigrosChart chart;
  final String? audioPath;
  final String? coverPath;
}

/// 本地谱面库：保存谱面 JSON（以及可选的音频/曲绘），可再次打开。
class ChartLibrary {
  ChartLibrary._();

  static const _audioExtensions = ['.mp3', '.ogg', '.wav', '.flac', '.m4a'];
  static const _imageExtensions = ['.jpg', '.jpeg', '.png', '.webp'];

  static Future<Directory> _directory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/phigros_integrated_box/charts');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 列出已保存的谱面（按保存时间倒序）。
  static Future<List<SavedChartInfo>> list() async {
    try {
      final dir = await _directory();
      final entries = await dir.list().toList();
      final result = <SavedChartInfo>[];

      for (final entity in entries) {
        if (entity is Directory) {
          final metaFile = File('${entity.path}/meta.json');
          if (!await metaFile.exists()) continue;
          try {
            final decoded = jsonDecode(await metaFile.readAsString());
            if (decoded is! Map<String, dynamic>) continue;
            result.add(
              SavedChartInfo(
                id: entity.uri.pathSegments
                    .where((segment) => segment.isNotEmpty)
                    .last,
                title: decoded['title'] as String? ?? '未命名谱面',
                noteCount: (decoded['noteCount'] as num?)?.toInt() ?? 0,
                savedAt:
                    DateTime.tryParse(decoded['savedAt'] as String? ?? '') ??
                        DateTime.fromMillisecondsSinceEpoch(0),
                composer: decoded['composer'] as String?,
                difficulty: decoded['difficulty'] as String?,
                charter: decoded['charter'] as String?,
                hasAudio: decoded['hasAudio'] == true,
                hasCover: decoded['hasCover'] == true,
              ),
            );
          } on Object {
            // 跳过损坏条目。
          }
        } else if (entity is File && entity.path.endsWith('.json')) {
          // 兼容旧版单文件格式。
          try {
            final decoded = jsonDecode(await entity.readAsString());
            if (decoded is! Map<String, dynamic>) continue;
            if (decoded['json'] is! Map) continue;
            result.add(
              SavedChartInfo(
                id: entity.path.split(RegExp(r'[/\\]')).last,
                title: decoded['title'] as String? ?? '未命名谱面',
                noteCount: (decoded['noteCount'] as num?)?.toInt() ?? 0,
                savedAt:
                    DateTime.tryParse(decoded['savedAt'] as String? ?? '') ??
                        DateTime.fromMillisecondsSinceEpoch(0),
                composer: decoded['composer'] as String?,
                difficulty: decoded['difficulty'] as String?,
                charter: decoded['charter'] as String?,
              ),
            );
          } on Object {
            // 跳过损坏条目。
          }
        }
      }

      result.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return result;
    } on Object {
      return const [];
    }
  }

  /// 保存谱面（原始 JSON + 可选音频/曲绘）。
  static Future<SavedChartInfo> save(
    PhigrosChart chart,
    Map<String, dynamic> json, {
    Uint8List? audio,
    String? audioName,
    Uint8List? cover,
    String? coverName,
  }) async {
    final dir = await _directory();
    final id = 'chart_${DateTime.now().millisecondsSinceEpoch}';
    final chartDir = Directory('${dir.path}/$id');
    await chartDir.create(recursive: true);

    final audioExt = audio != null && audioName != null
        ? _extensionOf(audioName, _audioExtensions)
        : null;
    final coverExt = cover != null && coverName != null
        ? _extensionOf(coverName, _imageExtensions)
        : null;

    if (audio != null && audioExt != null) {
      await File('${chartDir.path}/audio$audioExt').writeAsBytes(audio);
    }
    if (cover != null && coverExt != null) {
      await File('${chartDir.path}/cover$coverExt').writeAsBytes(cover);
    }

    await File('${chartDir.path}/chart.json').writeAsString(jsonEncode(json));

    final now = DateTime.now();
    final meta = <String, dynamic>{
      'title': chart.title,
      'composer': chart.composer,
      'difficulty': chart.difficulty,
      'charter': chart.charter,
      'noteCount': chart.noteCount,
      'savedAt': now.toIso8601String(),
      'hasAudio': audio != null && audioExt != null,
      'hasCover': cover != null && coverExt != null,
    };
    await File('${chartDir.path}/meta.json').writeAsString(jsonEncode(meta));

    return SavedChartInfo(
      id: id,
      title: chart.title ?? '未命名谱面',
      noteCount: chart.noteCount,
      savedAt: now,
      composer: chart.composer,
      difficulty: chart.difficulty,
      charter: chart.charter,
      hasAudio: audio != null && audioExt != null,
      hasCover: cover != null && coverExt != null,
    );
  }

  /// 读取并解析已保存的谱面（含音频/曲绘路径）。
  static Future<LoadedChart?> load(SavedChartInfo info) async {
    try {
      final dir = await _directory();
      final chartDir = Directory('${dir.path}/${info.id}');

      if (await chartDir.exists()) {
        final chartFile = File('${chartDir.path}/chart.json');
        if (!await chartFile.exists()) return null;
        final decoded = jsonDecode(await chartFile.readAsString());
        if (decoded is! Map<String, dynamic>) return null;
        final chart = RpeParser.tryParse(decoded) ?? PhigrosChart.fromJson(decoded);
        return LoadedChart(
          chart: chart,
          audioPath: await _findAsset(chartDir, _audioExtensions),
          coverPath: await _findAsset(chartDir, _imageExtensions),
        );
      }

      // 兼容旧版单文件格式。
      final file = File('${dir.path}/${info.id}');
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final raw = decoded['json'];
      if (raw is! Map<String, dynamic>) return null;
      final chart = RpeParser.tryParse(raw) ?? PhigrosChart.fromJson(raw);
      return LoadedChart(chart: chart);
    } on Object {
      return null;
    }
  }

  /// 删除已保存的谱面。
  static Future<void> delete(SavedChartInfo info) async {
    try {
      final dir = await _directory();
      final chartDir = Directory('${dir.path}/${info.id}');
      if (await chartDir.exists()) {
        await chartDir.delete(recursive: true);
        return;
      }
      final file = File('${dir.path}/${info.id}');
      if (await file.exists()) {
        await file.delete();
      }
    } on Object {
      // 忽略删除失败。
    }
  }

  static String _extensionOf(String name, List<String> candidates) {
    final lower = name.toLowerCase();
    for (final ext in candidates) {
      if (lower.endsWith(ext)) return ext;
    }
    return candidates.first;
  }

  static Future<String?> _findAsset(
    Directory dir,
    List<String> extensions,
  ) async {
    if (!await dir.exists()) return null;
    final files = await dir.list().where((e) => e is File).toList();
    for (final entity in files) {
      final file = entity as File;
      final lower = file.path.toLowerCase();
      if (extensions.any(lower.endsWith)) {
        return file.path;
      }
    }
    return null;
  }
}
