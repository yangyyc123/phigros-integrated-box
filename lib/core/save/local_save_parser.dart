import 'dart:convert';

import '../crypto/phigros_aes.dart';
import '../data/score.dart';
import '../data/song.dart';

/// 本地存档解析结果。
class LocalSaveParseResult {
  const LocalSaveParseResult({
    required this.scores,
    required this.otherEntries,
    required this.entryCount,
  });

  /// 解析出的成绩。
  final List<Score> scores;

  /// 非成绩键值（解密后的明文），例如 playerID。
  final Map<String, String> otherEntries;

  /// XML 中 `<string>` 条目总数。
  final int entryCount;
}

/// 解析 Phigros 本地存档。
///
/// 支持的输入：
/// - `com.PigeonGames.Phigros.v2.playerprefs.xml` 的内容（Unity PlayerPrefs 格式）；
/// - 游戏内「导出存档」得到的整段 Base64 字符串（解码后是 XML）；
/// - 经过 URL 编码的 XML；
/// - 已经解密过的 XML（值是明文 JSON）。
class LocalSaveParser {
  LocalSaveParser._();

  static final RegExp _recordKey =
      RegExp(r'^(.+)\.Record\.(EZ|HD|IN|AT)$');

  static final RegExp _stringTag = RegExp(
    r'<string\s+name="([^"]*)"\s*>([^<]*)</string>',
    caseSensitive: false,
  );

  static bool _looksLikeXml(String text) =>
      text.contains('<map') || text.contains('<string');

  /// 解析入口。
  static LocalSaveParseResult parse(String raw) {
    if (raw.trim().isEmpty) {
      throw const FormatException('存档内容为空');
    }
    final xml = _normalize(raw);
    if (!_looksLikeXml(xml)) {
      throw const FormatException(
        '无法识别的存档格式：请提供 playerprefs.xml 文件内容或游戏内导出的字符串',
      );
    }

    final scores = <Score>[];
    final others = <String, String>{};
    var entryCount = 0;

    for (final match in _stringTag.allMatches(xml)) {
      entryCount++;
      final encodedKey = _xmlUnescape(match.group(1)!);
      final encodedValue = _xmlUnescape(match.group(2)!);

      final key = _tryDecrypt(encodedKey);
      final value = _tryDecrypt(encodedValue);
      final keyText = key ?? encodedKey;
      final valueText = value ?? encodedValue;

      final record = _recordKey.firstMatch(keyText);
      if (record != null) {
        final parsed = _parseScoreJson(valueText);
        final difficulty = Difficulty.fromLabel(record.group(2)!);
        if (parsed != null && difficulty != null) {
          scores.add(
            Score(
              songId: record.group(1)!,
              difficulty: difficulty,
              score: parsed.$1,
              accuracy: parsed.$2,
              fullCombo: parsed.$3,
            ),
          );
          continue;
        }
      }
      others[keyText] = valueText;
    }

    if (entryCount == 0) {
      throw const FormatException('存档中没有找到任何 <string> 条目');
    }

    return LocalSaveParseResult(
      scores: List.unmodifiable(scores),
      otherEntries: Map.unmodifiable(others),
      entryCount: entryCount,
    );
  }

  /// 把各种包装形式归一化为 XML 文本。
  static String _normalize(String raw) {
    var text = raw.trim();

    // URL 编码的 XML。
    if (text.contains('%3C') || text.contains('%3c')) {
      try {
        text = Uri.decodeComponent(text);
      } on FormatException {
        // 忽略，继续尝试其他形式。
      }
    }
    if (_looksLikeXml(text)) return text;

    // Base64 包裹的 XML（游戏内导出字符串常见形式）。
    final compact = text.replaceAll(RegExp(r'\s'), '');
    try {
      final decoded = utf8.decode(base64Decode(compact), allowMalformed: true);
      if (_looksLikeXml(decoded)) return decoded;
    } on FormatException {
      // 不是 Base64。
    }
    return text;
  }

  /// 尝试解密一个 Base64 字符串；失败则返回 null。
  static String? _tryDecrypt(String encoded) {
    try {
      return PhigrosCipher.decryptLocalString(encoded);
    } on Object {
      return null;
    }
  }

  /// 解析成绩 JSON：`{"s":992580,"a":99.17,"c":1}`。
  static (int, double, bool)? _parseScoreJson(String text) {
    try {
      final json = jsonDecode(text);
      if (json is! Map) return null;
      final score = json['s'];
      final accuracy = json['a'];
      final combo = json['c'];
      if (score is! num || accuracy is! num) return null;
      return (
        score.toInt(),
        accuracy.toDouble(),
        combo is num ? combo.toInt() != 0 : false,
      );
    } on FormatException {
      return null;
    }
  }

  static String _xmlUnescape(String text) => text
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}
