import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;

/// 云存档登录/拉取异常。
class CloudLoginException implements Exception {
  CloudLoginException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// TapTap 登录二维码。
class TapTapQrCode {
  const TapTapQrCode({
    required this.deviceCode,
    required this.url,
    required this.expiresIn,
    required this.interval,
  });

  final String deviceCode;
  final String url;
  final int expiresIn;
  final int interval;
}

/// TapTap token。
class TapTapToken {
  const TapTapToken({
    required this.kid,
    required this.token,
    required this.tokenType,
    required this.macKey,
    required this.macAlgorithm,
    required this.scope,
  });

  final String kid;
  final String token;
  final String tokenType;
  final String macKey;
  final String macAlgorithm;
  final String scope;
}

/// TapTap 用户资料。
class TapTapProfile {
  const TapTapProfile({
    required this.openId,
    required this.unionId,
    required this.name,
    required this.gender,
    required this.avatar,
  });

  final String openId;
  final String unionId;
  final String name;
  final String gender;
  final String avatar;
}

/// LeanCloud 登录结果。
class CloudLoginSession {
  const CloudLoginSession({
    required this.sessionToken,
    required this.userId,
  });

  final String sessionToken;
  final String userId;
}

/// 一条云存档记录。
class CloudSaveEntry {
  const CloudSaveEntry({
    required this.objectId,
    required this.name,
    required this.summary,
    required this.updatedAt,
    required this.url,
    this.size,
  });

  final String objectId;
  final String name;
  final String summary;
  final DateTime? updatedAt;
  final String url;
  final int? size;
}

/// TapTap 扫码登录 → LeanCloud session → 云存档列表。
class CloudLoginClient {
  CloudLoginClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  static const String _codeUrl =
      'https://accounts.tapapis.cn/oauth2/v1/device/code';
  static const String _tokenUrl =
      'https://accounts.tapapis.cn/oauth2/v1/token';
  static const String _profileUrl =
      'https://open.tapapis.cn/account/profile/v1';
  static const String _cloudServer =
      'https://rak3ffdi.cloud.tds1.tapapis.cn';
  static const String _appKey =
      'Qr9AEqtuoSVS3zeD6iVbM4ZC0AtkJcQ89tywVyi0';
  static const String _clientId = 'rAK3FfdieFob2Nn8Am';

  late final String _deviceId = _generateDeviceId();

  static String _generateDeviceId() {
    final millis = DateTime.now().millisecondsSinceEpoch;
    final random = math.Random().nextInt(114514);
    return 'PhigrosIntegratedBox-1.2.0-$millis-$random';
  }

  String get _deviceInfo => jsonEncode({'device_id': _deviceId});

  /// 请求登录二维码。
  Future<TapTapQrCode> requestQrCode() async {
    final response = await _http
        .post(
          Uri.parse(_codeUrl),
          body: <String, String>{
            'client_id': _clientId,
            'response_type': 'device_code',
            'scope': 'public_profile',
            'version': '2.1',
            'platform': 'unity',
            'info': _deviceInfo,
          },
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw CloudLoginException(
        '获取登录二维码失败（HTTP ${response.statusCode}）：'
        '${_shortBody(response.bodyBytes)}',
      );
    }
    final json = _decode(response.bodyBytes);
    final data = json['data'] as Map<String, dynamic>? ?? const {};
    final url = data['qrcode_url'] as String? ?? '';
    if (url.isEmpty) {
      throw CloudLoginException('登录二维码响应缺少 qrcode_url');
    }
    return TapTapQrCode(
      deviceCode: data['device_code'] as String? ?? '',
      url: url,
      expiresIn: (data['expires_in'] as num?)?.toInt() ?? 300,
      interval: (data['interval'] as num?)?.toInt() ?? 5,
    );
  }

  /// 轮询登录状态：未完成返回 null，完成返回 token。
  Future<TapTapToken?> pollToken(TapTapQrCode qr) async {
    final response = await _http
        .post(
          Uri.parse(_tokenUrl),
          body: <String, String>{
            'grant_type': 'device_token',
            'client_id': _clientId,
            'secret_type': 'hmac-sha-1',
            'code': qr.deviceCode,
            'version': '1.0',
            'platform': 'unity',
            'info': _deviceInfo,
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      final json = _decode(response.bodyBytes);
      final data = json['data'] as Map<String, dynamic>? ?? const {};
      return TapTapToken(
        kid: data['kid'] as String? ?? '',
        token: (data['access_token'] ?? data['token']) as String? ?? '',
        tokenType: (data['token_type'] ?? data['tokenType']) as String? ?? '',
        macKey: (data['mac_key'] ?? data['macKey']) as String? ?? '',
        macAlgorithm:
            (data['mac_algorithm'] ?? data['macAlgorithm']) as String? ?? '',
        scope: data['scope'] as String? ?? '',
      );
    }

    // 未完成 / 拒绝。
    String? error;
    try {
      final json = _decode(response.bodyBytes);
      final data = json['data'];
      if (data is Map) error = data['error'] as String?;
    } on Object {
      error = null;
    }
    switch (error) {
      case 'authorization_pending':
      case 'authorization_waiting':
        return null;
      case 'access_denied':
        throw CloudLoginException('你拒绝了授权');
      default:
        throw CloudLoginException(
          '登录失败（HTTP ${response.statusCode}）：'
          '${_shortBody(response.bodyBytes)}',
        );
    }
  }

  /// 获取 TapTap 用户资料（MAC 签名）。
  Future<TapTapProfile> fetchProfile(TapTapToken token) async {
    final uri = Uri.parse('$_profileUrl?client_id=$_clientId');
    final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final nonce = math.Random().nextInt(1 << 31).toString();
    final pathAndQuery = uri.hasQuery
        ? '${uri.path}?${uri.query}'
        : uri.path;
    final normalized =
        '$timestamp\n$nonce\nGET\n$pathAndQuery\n${uri.host}\n443\n\n';
    final mac = _hmacBase64(token.macAlgorithm, token.macKey, normalized);
    final authorization =
        'MAC id="${token.kid}",ts="$timestamp",nonce="$nonce",mac="$mac"';

    final response = await _http.get(
      uri,
      headers: {'Authorization': authorization},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw CloudLoginException(
        '获取用户资料失败（HTTP ${response.statusCode}）：'
        '${_shortBody(response.bodyBytes)}',
      );
    }
    final json = _decode(response.bodyBytes);
    final data = json['data'] as Map<String, dynamic>? ?? const {};
    return TapTapProfile(
      openId: data['openid'] as String? ?? '',
      unionId: data['unionid'] as String? ?? '',
      name: data['name'] as String? ?? '',
      gender: data['gender'] as String? ?? '',
      avatar: data['avatar'] as String? ?? '',
    );
  }

  /// 用 TapTap 资料登录 LeanCloud，换取 session token。
  Future<CloudLoginSession> login(
    TapTapProfile profile,
    TapTapToken token,
  ) async {
    final body = <String, dynamic>{
      'authData': <String, dynamic>{
        'taptap': <String, dynamic>{
          'kid': token.kid,
          'access_token': token.token,
          'token_type': token.tokenType,
          'mac_key': token.macKey,
          'mac_algorithm': token.macAlgorithm,
          'openid': profile.openId,
          'name': profile.name,
          'avatar': profile.avatar,
          'unionid': profile.unionId,
        },
      },
    };

    final response = await _http.post(
      Uri.parse('$_cloudServer/1.1/users'),
      headers: <String, String>{
        'X-LC-Id': _clientId,
        'X-LC-Sign': _lcSign(),
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw CloudLoginException(
        'LeanCloud 登录失败（HTTP ${response.statusCode}）：'
        '${_shortBody(response.bodyBytes)}',
      );
    }
    final json = _decode(response.bodyBytes);
    final sessionToken = json['sessionToken'] as String? ?? '';
    if (sessionToken.isEmpty) {
      throw CloudLoginException('LeanCloud 登录响应缺少 sessionToken');
    }
    return CloudLoginSession(
      sessionToken: sessionToken,
      userId: json['objectId'] as String? ?? '',
    );
  }

  /// 查询当前用户的云存档列表。
  Future<List<CloudSaveEntry>> listSaves(CloudLoginSession session) async {
    final where = jsonEncode(<String, dynamic>{
      'user': <String, dynamic>{
        '__type': 'Pointer',
        'className': '_User',
        'objectId': session.userId,
      },
    });
    final uri = Uri.parse('$_cloudServer/1.1/classes/_GameSave').replace(
      queryParameters: <String, String>{
        'where': where,
        'limit': '100',
        'order': '-updatedAt',
      },
    );

    final response = await _http.get(
      uri,
      headers: <String, String>{
        'X-LC-Id': _clientId,
        'X-LC-Sign': _lcSign(),
        'X-LC-Session': session.sessionToken,
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw CloudLoginException(
        '获取云存档列表失败（HTTP ${response.statusCode}）：'
        '${_shortBody(response.bodyBytes)}',
      );
    }
    final json = _decode(response.bodyBytes);
    final results = (json['results'] as List? ?? const [])
        .whereType<Map<String, dynamic>>();
    final entries = <CloudSaveEntry>[];
    for (final item in results) {
      final gameFile = item['gameFile'];
      final url = gameFile is Map ? gameFile['url'] as String? : null;
      if (url == null || url.isEmpty) continue;
      final meta = gameFile is Map ? gameFile['metaData'] : null;
      final size = meta is Map ? (meta['size'] as num?)?.toInt() : null;
      entries.add(
        CloudSaveEntry(
          objectId: item['objectId'] as String? ?? '',
          name: item['name'] as String? ?? '',
          summary: item['summary'] as String? ?? '',
          updatedAt: DateTime.tryParse(item['updatedAt'] as String? ?? ''),
          url: url,
          size: size,
        ),
      );
    }
    return entries;
  }

  /// 下载云存档 zip。
  Future<Uint8List> download(String url) async {
    final response =
        await _http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw CloudLoginException('下载云存档失败（HTTP ${response.statusCode}）');
    }
    return response.bodyBytes;
  }

  void dispose() {
    _http.close();
  }

  // ---------------------------------------------------------------- 工具

  String _lcSign() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final hash = crypto.md5
        .convert(utf8.encode('$timestamp$_appKey'))
        .toString();
    return '$hash,$timestamp';
  }

  static String _hmacBase64(String algorithm, String key, String message) {
    final keyBytes = utf8.encode(key);
    final messageBytes = utf8.encode(message);
    final digest = switch (algorithm) {
      'hmac-sha-256' => crypto.Hmac(crypto.sha256, keyBytes)
          .convert(messageBytes),
      _ => crypto.Hmac(crypto.sha1, keyBytes).convert(messageBytes),
    };
    return base64Encode(digest.bytes);
  }

  static Map<String, dynamic> _decode(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  static String _shortBody(Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    return text.length > 300 ? text.substring(0, 300) : text;
  }
}
