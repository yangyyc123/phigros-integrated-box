import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../data/score.dart';
import '../data/song.dart';

/// 本地缓存的存档（用于重启后恢复当前导入的成绩）。
class CachedSave {
  const CachedSave({
    required this.scores,
    this.rawText,
    this.source,
    this.otherEntries = const {},
  });

  final List<Score> scores;
  final String? rawText;
  final String? source;
  final Map<String, String> otherEntries;
}

/// 把当前存档缓存到应用文档目录，启动时可恢复。
class SaveCache {
  SaveCache._();

  static Future<File> _file() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/phigros_integrated_box');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/last_save.json');
  }

  static Future<void> save({
    required List<Score> scores,
    String? rawText,
    String? source,
    Map<String, String> otherEntries = const {},
  }) async {
    try {
      final file = await _file();
      await file.writeAsString(
        jsonEncode(<String, dynamic>{
          'source': source,
          'rawText': rawText,
          'otherEntries': otherEntries,
          'scores': [
            for (final score in scores)
              <String, dynamic>{
                'songId': score.songId,
                'difficulty': score.difficulty.name,
                'score': score.score,
                'accuracy': score.accuracy,
                'fullCombo': score.fullCombo,
              },
          ],
        }),
      );
    } on Object {
      // 缓存失败不影响主流程。
    }
  }

  static Future<CachedSave?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final rawScores = decoded['scores'];
      if (rawScores is! List || rawScores.isEmpty) return null;

      final scores = <Score>[];
      for (final item in rawScores) {
        if (item is! Map) continue;
        final difficultyName = item['difficulty'] as String? ?? 'ez';
        final difficulty = Difficulty.values.firstWhere(
          (value) => value.name == difficultyName,
          orElse: () => Difficulty.ez,
        );
        scores.add(
          Score(
            songId: item['songId'] as String? ?? '',
            difficulty: difficulty,
            score: (item['score'] as num?)?.toInt() ?? 0,
            accuracy: (item['accuracy'] as num?)?.toDouble() ?? 0,
            fullCombo: item['fullCombo'] == true,
          ),
        );
      }
      if (scores.isEmpty) return null;

      final rawEntries = decoded['otherEntries'];
      return CachedSave(
        scores: List.unmodifiable(scores),
        rawText: decoded['rawText'] as String?,
        source: decoded['source'] as String?,
        otherEntries: rawEntries is Map
            ? {
                for (final entry in rawEntries.entries)
                  entry.key.toString(): entry.value.toString(),
              }
            : const {},
      );
    } on Object {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        await file.delete();
      }
    } on Object {
      // 忽略。
    }
  }
}
