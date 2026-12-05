import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../chart/chart.dart';
import '../chart/rpe_parser.dart';

/// 解析 Phira 谱面包（PEZ，本质是 ZIP）。
///
/// 包内通常包含：
/// - `info.yml`：Phira 元信息（`chart` 字段指向谱面文件）；
/// - `info.txt`：RPE 元信息；
/// - `{id}.json`：谱面 JSON（RPE 或官方格式）；
/// - `{id}.mp3` / `{id}.jpg`：音乐与曲绘。
class ChartPackage {
  ChartPackage._();

  /// 从 PEZ 字节解析出谱面；失败时返回 null。
  static PhigrosChart? parse(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      return null;
    }

    String? chartName;
    final jsonFiles = <String, List<int>>{};

    for (final file in archive) {
      if (!file.isFile) continue;
      final name = file.name;
      final lower = name.toLowerCase();
      if (lower.endsWith('.yml') || lower.endsWith('.yaml')) {
        final text = _decodeUtf8(file.content as List<int>);
        chartName ??= _chartFromInfoYml(text);
      } else if (lower.endsWith('.json')) {
        jsonFiles[name] = file.content as List<int>;
      }
    }

    Map<String, dynamic>? json;
    List<int>? payload;
    if (chartName != null && jsonFiles.containsKey(chartName)) {
      payload = jsonFiles[chartName];
    } else if (jsonFiles.isNotEmpty) {
      // 优先选择看起来像谱面的文件（含 judgeLineList / BPMList）。
      for (final entry in jsonFiles.entries) {
        final text = _decodeUtf8(entry.value);
        if (text.contains('judgeLineList') || text.contains('BPMList')) {
          payload = entry.value;
          break;
        }
      }
      payload ??= jsonFiles.values.first;
    }
    if (payload == null) return null;

    try {
      final decoded = jsonDecode(_decodeUtf8(payload));
      if (decoded is! Map<String, dynamic>) return null;
      json = decoded;
    } on Object {
      return null;
    }

    final rpe = RpeParser.tryParse(json);
    if (rpe != null) return rpe;

    // 官方格式：含 judgeLineList 与 note.time。
    if (json['judgeLineList'] is List) {
      return PhigrosChart.fromJson(json);
    }
    return null;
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
