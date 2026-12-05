import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart'
    show AESEngine, CBCBlockCipher, KeyParameter, ParametersWithIV;

/// Phigros 存档加解密封装。
///
/// 本地存档（`com.PigeonGames.Phigros.v2.playerprefs.xml`）里每个键和值都是
/// 独立的 AES-256-CBC 密文；云存档 zip 内每个条目同样是
/// `[1 字节版本号] + AES-256-CBC(明文)`。
class PhigrosCipher {
  PhigrosCipher._();

  static const int blockSize = 16;

  /// 本地存档 AES-256 密钥（32 字节）。
  ///
  /// 来源于游戏内嵌的轮密钥表前 32 字节，经官方测试向量验证。
  static final Uint8List localKey = Uint8List.fromList(<int>[
    98, 127, 241, 148, 33, 133, 224, 17,
    200, 21, 232, 30, 99, 155, 154, 0,
    0, 28, 118, 107, 130, 108, 41, 189,
    150, 87, 133, 137, 241, 154, 111, 214,
  ]);

  /// 本地存档 CBC 初始向量。
  static final Uint8List localIv = Uint8List.fromList(<int>[
    190, 86, 22, 127, 131, 218, 59, 239,
    239, 248, 24, 97, 165, 197, 243, 205,
  ]);

  /// 云存档 AES 密钥。
  static final Uint8List cloudKey =
      base64Decode('6Jaa0qVAJZuXkZCLiOa/Ax5tIZVu+taKUN1V1nqwkks=');

  /// 云存档 CBC 初始向量。
  static final Uint8List cloudIv =
      base64Decode('Kk/wisgNYwcAV8WVGMgyUw==');

  /// 标准 AES-256-CBC 解密，并去除 PKCS#7 填充。
  ///
  /// 密文长度必须是 16 的整数倍，否则抛出 [FormatException]。
  static Uint8List aesCbcDecrypt(
    Uint8List key,
    Uint8List iv,
    Uint8List cipherText,
  ) {
    if (cipherText.isEmpty || cipherText.length % blockSize != 0) {
      throw FormatException(
        '密文长度 ${cipherText.length} 不是 $blockSize 的正整数倍',
      );
    }
    final cipher = CBCBlockCipher(AESEngine())
      ..init(false, ParametersWithIV(KeyParameter(key), iv));
    final out = Uint8List(cipherText.length);
    for (var offset = 0; offset < cipherText.length; offset += blockSize) {
      cipher.processBlock(cipherText, offset, out, offset);
    }
    return _stripPkcs7(out);
  }

  /// 标准 AES-256-CBC 加密，并附加 PKCS#7 填充。
  static Uint8List aesCbcEncrypt(
    Uint8List key,
    Uint8List iv,
    Uint8List plainText,
  ) {
    final padded = _addPkcs7(plainText);
    final cipher = CBCBlockCipher(AESEngine())
      ..init(true, ParametersWithIV(KeyParameter(key), iv));
    final out = Uint8List(padded.length);
    for (var offset = 0; offset < padded.length; offset += blockSize) {
      cipher.processBlock(padded, offset, out, offset);
    }
    return out;
  }

  /// 解密本地存档中的一个 Base64 字符串（键或值），返回 UTF-8 明文。
  ///
  /// 输入可以带 URL 编码（如 `%2F`），会先做一次 [Uri.decodeComponent]。
  static String decryptLocalString(String encoded) {
    final bytes = _decodeBase64(encoded);
    final plain = aesCbcDecrypt(localKey, localIv, bytes);
    return utf8.decode(plain, allowMalformed: true);
  }

  /// 按云存档条目格式解密：首字节版本号 + AES-256-CBC 密文。
  static ({int version, Uint8List data}) decryptCloudEntry(
    Uint8List entry,
  ) {
    if (entry.isEmpty) {
      throw const FormatException('存档条目为空');
    }
    final version = entry[0];
    final plain = aesCbcDecrypt(
      cloudKey,
      cloudIv,
      Uint8List.sublistView(entry, 1),
    );
    return (version: version, data: plain);
  }

  /// 按云存档条目格式加密。
  static Uint8List encryptCloudEntry(int version, Uint8List plain) {
    final cipherText = aesCbcEncrypt(cloudKey, cloudIv, plain);
    return Uint8List(1 + cipherText.length)
      ..[0] = version
      ..setRange(1, 1 + cipherText.length, cipherText);
  }

  // ---------------------------------------------------------------- 内部工具

  static Uint8List _decodeBase64(String text) {
    var value = text.trim();
    if (value.contains('%')) {
      try {
        value = Uri.decodeComponent(value);
      } on FormatException {
        // 不是 URL 编码，保持原样。
      }
    }
    value = value.replaceAll(RegExp(r'\s'), '');
    return base64Decode(value);
  }

  static Uint8List _stripPkcs7(Uint8List data) {
    if (data.isEmpty) {
      throw const FormatException('解密结果为空');
    }
    final pad = data.last;
    if (pad < 1 || pad > blockSize || pad > data.length) {
      throw const FormatException('PKCS#7 填充不合法，密钥或数据不匹配');
    }
    for (var i = data.length - pad; i < data.length; i++) {
      if (data[i] != pad) {
        throw const FormatException('PKCS#7 填充不合法，密钥或数据不匹配');
      }
    }
    return Uint8List.sublistView(data, 0, data.length - pad);
  }

  static Uint8List _addPkcs7(Uint8List data) {
    final pad = blockSize - (data.length % blockSize);
    final out = Uint8List(data.length + pad);
    out.setRange(0, data.length, data);
    for (var i = data.length; i < out.length; i++) {
      out[i] = pad;
    }
    return out;
  }
}
