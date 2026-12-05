import 'dart:convert';
import 'dart:typed_data';

import '../crypto/phigros_aes.dart';
import '../data/score.dart';

/// 将解析出的存档重新导出为 Phigros 本地存档 XML
/// （`com.PigeonGames.Phigros.v2.playerprefs.xml` 格式）。
///
/// 每个键和值都使用本地存档的 AES-256-CBC 加密，并做 URL 编码，
/// 与游戏实际使用的一致。
class LocalSaveExporter {
  LocalSaveExporter._();

  static String exportXml({
    required List<Score> scores,
    required Map<String, String> otherEntries,
  }) {
    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="utf-8"?>')
      ..writeln('<map>');

    for (final entry in otherEntries.entries) {
      _writeEntry(buffer, entry.key, entry.value);
    }
    for (final score in scores) {
      final key = '${score.songId}.Record.${score.difficulty.label}';
      final value = jsonEncode(<String, Object>{
        's': score.score,
        'a': score.accuracy,
        'c': score.fullCombo || score.isAllPerfect ? 1 : 0,
      });
      _writeEntry(buffer, key, value);
    }

    buffer.writeln('</map>');
    return buffer.toString();
  }

  static void _writeEntry(StringBuffer buffer, String key, String value) {
    buffer.writeln(
      '  <string name="${encryptLocalString(key)}">'
      '${encryptLocalString(value)}</string>',
    );
  }

  /// 加密单段文本：AES-256-CBC → Base64 → URL 编码。
  static String encryptLocalString(String text) {
    final bytes = Uint8List.fromList(utf8.encode(text));
    final encrypted = PhigrosCipher.aesCbcEncrypt(
      PhigrosCipher.localKey,
      PhigrosCipher.localIv,
      bytes,
    );
    return Uri.encodeComponent(base64Encode(encrypted));
  }
}
