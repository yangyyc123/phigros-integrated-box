import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_info.dart';

/// GitHub 上的一个新版本。
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.notes,
    required this.url,
    this.publishedAt,
  });

  final String version;
  final String notes;
  final String url;
  final DateTime? publishedAt;
}

/// 检查 GitHub Releases 是否有新版本。
class UpdateChecker {
  UpdateChecker._();

  static const String _apiUrl =
      'https://api.github.com/repos/$kAppRepo/releases/latest';

  /// 查询最新 Release；无更新或失败时返回 null。
  static Future<AppUpdate?> check({http.Client? client}) async {
    final httpClient = client ?? http.Client();
    try {
      final response = await httpClient.get(
        Uri.parse(_apiUrl),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'PhigrosIntegratedBox',
        },
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;

      final tag = (decoded['tag_name'] as String? ?? '').trim();
      final remoteVersion = tag.replaceFirst(RegExp(r'^[vV]'), '');
      if (remoteVersion.isEmpty) return null;
      if (!isNewer(remoteVersion, kAppVersion)) return null;

      return AppUpdate(
        version: remoteVersion,
        notes: (decoded['body'] as String? ?? '').trim(),
        url: decoded['html_url'] as String? ??
            'https://github.com/$kAppRepo/releases',
        publishedAt: DateTime.tryParse(decoded['published_at'] as String? ?? ''),
      );
    } on Object {
      return null;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  /// 判断 `remote` 是否比 `local` 新（支持 `1.2.0` / `1.2` / 带 `+build`）。
  static bool isNewer(String remote, String local) {
    final a = _parse(remote);
    final b = _parse(local);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      if (a[i] > b[i]) return true;
      if (a[i] < b[i]) return false;
    }
    return false;
  }

  static List<int>? _parse(String version) {
    final core = version.split('+').first.trim();
    final parts = core.split('.');
    if (parts.isEmpty || parts.length > 3) return null;
    final result = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null) return null;
      result.add(value);
    }
    while (result.length < 3) {
      result.add(0);
    }
    return result;
  }
}
