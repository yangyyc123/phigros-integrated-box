import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../chart/chart.dart';
import '../chart/rpe_parser.dart';

/// 解析结果：谱面 + 原始 JSON + 可选音频/曲绘（用于保存到本地谱面库）。
class ChartPackageResult {
  const ChartPackageResult({
    required this.chart,
    required this.json,
    this.audio,
    this.audioName,
    this.cover,
    this.coverName,
  });

  final PhigrosChart chart;
  final Map<String, dynamic> json;

  /// 音乐文件字节（PEZ 内通常为 `{id}.mp3`）。
  final Uint8List? audio;
  final String? audioName;

  /// 曲绘字节（PEZ 内通常为 `{id}.jpg`）。
  final Uint8List? cover;
  final String? coverName;
}

/// 解析 Phira 谱面包（PEZ，本质是 ZIP）。
///
/// 包内通常包含：
/// - `info.yml`：Phira 元信息（`chart` 字段指向谱面文件）；
/// - `info.txt`：RPE 元信息；
/// - `{id}.json`：谱面 JSON（RPE 或官方格式）；
/// - `{id}.mp3` / `{id}.jpg`：音乐与曲绘。
class ChartPackage {
  ChartPackage._();

  static const _audioExtensions = ['.mp3', '.ogg', '.wav', '.flac', '.m4a'];
  static const _imageExtensions = ['.jpg', '.jpeg', '.png', '.webp'];

  /// 从 PEZ 字节解析出谱面；失败时返回 null。
  static PhigrosChart? parse(Uint8List bytes) => parseWithJson(bytes)?.chart;

  /// 解析谱面并保留原始 JSON / 音频 / 曲绘。
  static ChartPackageResult? parseWithJson(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      return null;
    }

    String? chartName;
    final jsonFiles = <String, List<int>>{};
    final audioFiles = <String, List<int>>{};
    final imageFiles = <String, List<int>>{};

    for (final file in archive) {
      if (!file.isFile) continue;
      final name = file.name;
      final lower = name.toLowerCase();
      if (lower.endsWith('.yml') || lower.endsWith('.yaml')) {
        final text = _decodeUtf8(file.content as List<int>);
        chartName ??= _chartFromInfoYml(text);
      } else if (lower.endsWith('.json')) {
        jsonFiles[name] = file.content as List<int>;
      } else if (_audioExtensions.any(lower.endsWith)) {
        audioFiles[name] = file.content as List<int>;
      } else if (_imageExtensions.any(lower.endsWith)) {
        imageFiles[name] = file.content as List<int>;
      }
    }

    String? chartFile;
    List<int>? payload;
    if (chartName != null && jsonFiles.containsKey(chartName)) {
      chartFile = chartName;
      payload = jsonFiles[chartName];
    } else if (jsonFiles.isNotEmpty) {
      // 优先选择看起来像谱面的文件（含 judgeLineList / BPMList）。
      for (final entry in jsonFiles.entries) {
        final text = _decodeUtf8(entry.value);
        if (text.contains('judgeLineList') || text.contains('BPMList')) {
          chartFile = entry.key;
          payload = entry.value;
          break;
        }
      }
      payload ??= jsonFiles.values.first;
      chartFile ??= jsonFiles.keys.first;
    }
    if (payload == null) return null;

    final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(_decodeUtf8(payload));
      if (decoded is! Map<String, dynamic>) return null;
      json = decoded;
    } on Object {
      return null;
    }

    final rpe = RpeParser.tryParse(json);
    final chart = rpe ?? (json['judgeLineList'] is List
        ? PhigrosChart.fromJson(json)
        : null);
    if (chart == null) return null;

    // 以谱面文件名作为 id（如 `123.json` → `123`），优先匹配同名音频/曲绘。
    final baseName = (chartFile ?? '').split(RegExp(r'[/\\]')).last;
    final stem = baseName.contains('.')
        ? baseName.substring(0, baseName.lastIndexOf('.'))
        : baseName;

    final audioName = _pickAsset(audioFiles.keys, stem);
    final coverName = _pickAsset(imageFiles.keys, stem);

    return ChartPackageResult(
      chart: chart,
      json: json,
      audio: audioName == null ? null : Uint8List.fromList(audioFiles[audioName]!),
      audioName: audioName,
      cover: coverName == null ? null : Uint8List.fromList(imageFiles[coverName]!),
      coverName: coverName,
    );
  }

  /// 从文件名列表中选出与谱面 id 匹配的文件，否则取第一个。
  static String? _pickAsset(Iterable<String> names, String stem) {
    if (names.isEmpty) return null;
    for (final name in names) {
      final base = name.split(RegExp(r'[/\\]')).last;
      final withoutExt = base.contains('.')
          ? base.substring(0, base.lastIndexOf('.'))
          : base;
      if (withoutExt == stem) return name;
    }
    return names.first;
  }

  /// 从 `info.yml` 中提取 `chart:` 字段（简单行解析，避免引入 YAML 依赖）。
  static String? _chartFromInfoYml(String text) {
    for (final line in const LineSplitter().convert(text)) {
      final trimmed = line.trim();
      if (trimmed.startsWith('chart:')) {
        final value = trimmed.substring(6).trim();
        if (value.isNotEmpty && value != 'null') return value;
      }
    }
    return null;
  }

  static String _decodeUtf8(List<int> bytes) =>
      utf8.decode(bytes, allowMalformed: true);
}
