import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'phira_chart.dart';

/// Phira 在线谱库客户端。
///
/// 使用 Phira 官方公开 API（`https://phira.5wyxi.com`），无需登录即可浏览
/// 谱面列表与下载谱面包。仅用于个人浏览/查看，不重新分发谱面内容。
class PhiraApi {
  PhiraApi({http.Client? client, this.baseUrl = defaultBaseUrl})
      : _client = client ?? http.Client();

  static const String defaultBaseUrl = 'https://phira.5wyxi.com';

  final http.Client _client;
  final String baseUrl;

  /// 获取谱面列表。
  Future<PhiraChartPage> fetchCharts({
    int page = 0,
    int pageNum = 20,
    String? search,
    String? order,
    PhiraChartType type = PhiraChartType.any,
    List<String>? tags,
  }) async {
    final uri = Uri.parse('$baseUrl/chart').replace(
      queryParameters: <String, String>{
        'page': '$page',
        'pageNum': '$pageNum',
        'type': '${type.value}',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (order != null && order.isNotEmpty) 'order': order,
        if (tags != null && tags.isNotEmpty) 'tags': tags.join(','),
      },
    );

    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw PhiraApiException('请求失败（HTTP ${response.statusCode}）');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw PhiraApiException('响应格式异常');
    }
    final results = (decoded['results'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PhiraChart.fromJson)
        .toList(growable: false);
    return PhiraChartPage(
      count: (decoded['count'] as num?)?.toInt() ?? results.length,
      charts: results,
    );
  }

  /// 下载谱面文件（PEZ）。
  Future<Uint8List> download(String url) async {
    final response = await _client.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw PhiraApiException('下载失败（HTTP ${response.statusCode}）');
    }
    return response.bodyBytes;
  }

  void dispose() {
    _client.close();
  }
}

class PhiraApiException implements Exception {
  PhiraApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
