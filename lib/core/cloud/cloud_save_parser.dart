import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../crypto/phigros_aes.dart';
import '../data/score.dart';
import '../data/song.dart';

/// 解析云存档（`cloud.save`，本质是 ZIP，含 5 个条目）：
/// `gameRecord` / `gameProgress` / `settings` / `user` / `gameKey`。
///
/// 每个条目 = 1 字节版本号 + AES-256-CBC 密文；解密后为自定义二进制序列化。
class CloudSaveParser {
  CloudSaveParser._();

  /// 尝试解析云存档 zip，失败返回 null。
  static CloudSave? parse(Uint8List zipBytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } on Object {
      return null;
    }

    final entries = <String, Uint8List>{};
    for (final file in archive) {
      if (!file.isFile) continue;
      final name = file.name.split('/').last;
      entries[name] = Uint8List.fromList(file.content);
    }

    final gameRecordBytes = entries['gameRecord'];
    if (gameRecordBytes == null) return null;

    try {
      final recordPlain = _decryptEntry(gameRecordBytes);
      final scores = _parseGameRecord(recordPlain);

      String? nickname;
      final userBytes = entries['user'];
      if (userBytes != null) {
        try {
          nickname = _parseUserName(_decryptEntry(userBytes));
        } on Object {
          nickname = null;
        }
      }

      int? money;
      final progressBytes = entries['gameProgress'];
      if (progressBytes != null) {
        try {
          money = _parseMoney(_decryptEntry(progressBytes));
        } on Object {
          money = null;
        }
      }

      return CloudSave(scores: scores, nickname: nickname, money: money);
    } on Object {
      return null;
    }
  }

  static Uint8List _decryptEntry(Uint8List entry) {
    final result = PhigrosCipher.decryptCloudEntry(entry);
    return result.data;
  }

  // ------------------------------------------------------------ GameRecord

  static List<CloudRecord> _parseGameRecord(Uint8List data) {
    final reader = _BinaryReader(data);
    final records = <CloudRecord>[];
    final count = reader.read7BitInt();
    for (var i = 0; i < count; i++) {
      final songId = reader.readString();
      final recordLength = reader.readByte();
      final difficultyExistFlag = reader.readByte();
      final fullComboFlag = reader.readByte();
      var readLength = 2;
      var difficultyIndex = 0;
      while (readLength < recordLength) {
        if (((difficultyExistFlag >> difficultyIndex) & 1) != 0) {
          final score = reader.readInt32();
          final accuracy = reader.readFloat32();
          final difficulty = _difficultyAt(difficultyIndex);
          if (difficulty != null) {
            records.add(
              CloudRecord(
                songId: songId,
                difficulty: difficulty,
                score: score,
                accuracy: accuracy,
                fullCombo: ((fullComboFlag >> difficultyIndex) & 1) != 0,
              ),
            );
          }
          readLength += 8;
        }
        difficultyIndex++;
      }
    }
    return records;
  }

  static Difficulty? _difficultyAt(int index) {
    return switch (index) {
      0 => Difficulty.ez,
      1 => Difficulty.hd,
      2 => Difficulty.in_,
      3 => Difficulty.at,
      _ => null,
    };
  }

  // ------------------------------------------------------------ User

  /// 从 user 条目解析昵称（尽力解析，失败则忽略）。
  static String? _parseUserName(Uint8List data) {
    final reader = _BinaryReader(data);
    // 前两个字节是打包的布尔 / 保留位。
    reader.readByte();
    reader.readByte();
    final first = reader.readString();
    final second = reader.readString();
    // user 结构：字符串 1 通常是签名/昵称，字符串 2 通常是头像 key。
    if (first.isNotEmpty) return first;
    if (second.isNotEmpty) return second;
    return null;
  }

  // ------------------------------------------------------------ Money

  static int? _parseMoney(Uint8List data) {
    // gameProgress 结构复杂，这里只做保守解析：尝试从中找到 5 个 int 货币。
    // 失败时返回 null，不影响成绩解析。
    if (data.length < 32) return null;
    final reader = _BinaryReader(data);
    // 跳过打包布尔字节与 "3.0" 之类的完成标记字符串。
    reader.readByte();
    try {
      reader.readString();
    } on Object {
      return null;
    }
    // 剩余部分包含 challenge / money；这里不强行猜测，返回 null 表示未知。
    return null;
  }
}

/// 云存档中的一条成绩。
class CloudRecord {
  const CloudRecord({
    required this.songId,
    required this.difficulty,
    required this.score,
    required this.accuracy,
    required this.fullCombo,
  });

  final String songId;
  final Difficulty difficulty;
  final int score;
  final double accuracy;
  final bool fullCombo;

  Score toScore() => Score(
        songId: songId,
        difficulty: difficulty,
        score: score,
        accuracy: accuracy,
        fullCombo: fullCombo,
      );
}

/// 云存档解析结果。
class CloudSave {
  const CloudSave({
    required this.scores,
    this.nickname,
    this.money,
  });

  final List<CloudRecord> scores;
  final String? nickname;
  final int? money;

  List<Score> toScores() => scores.map((r) => r.toScore()).toList();
}

/// 小端二进制读取器（对应 .NET BinaryReader）。
class _BinaryReader {
  _BinaryReader(this._data);

  final Uint8List _data;
  int _offset = 0;

  int get remaining => _data.length - _offset;

  int readByte() {
    if (_offset >= _data.length) {
      throw FormatException('读取越界（byte）');
    }
    return _data[_offset++];
  }

  int read7BitInt() {
    var result = 0;
    var shift = 0;
    while (true) {
      final byte = readByte();
      result |= (byte & 0x7F) << shift;
      if ((byte & 0x80) == 0) break;
      shift += 7;
      if (shift > 35) throw const FormatException('7-bit 整数过长');
    }
    return result;
  }

  String readString() {
    final length = read7BitInt();
    if (length < 0 || _offset + length > _data.length) {
      throw const FormatException('字符串长度越界');
    }
    final bytes = _data.sublist(_offset, _offset + length);
    _offset += length;
    return utf8.decode(bytes, allowMalformed: true);
  }

  int readInt32() {
    if (_offset + 4 > _data.length) {
      throw const FormatException('读取越界（int32）');
    }
    final value = _data[_offset] |
        (_data[_offset + 1] << 8) |
        (_data[_offset + 2] << 16) |
        (_data[_offset + 3] << 24);
    _offset += 4;
    return value;
  }

  double readFloat32() {
    if (_offset + 4 > _data.length) {
      throw const FormatException('读取越界（float32）');
    }
    final view = ByteData.sublistView(_data, _offset, _offset + 4);
    _offset += 4;
    return view.getFloat32(0, Endian.little);
  }
}
