import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/core/phira/phira_api.dart';
import 'package:phigros_toolbox/core/phira/phira_chart.dart';

/// 真实联网测试：验证 Phira API 客户端可用。
///
/// 需要网络；在离线环境下会失败，属于预期。
void main() {
  test(
    '真实请求 Phira 谱面列表',
    () async {
      final api = PhiraApi();
      try {
        final page = await api.fetchCharts(
          page: 0,
          pageNum: 5,
          type: PhiraChartType.any,
        );
        expect(page.count, greaterThan(1000));
        expect(page.charts, hasLength(5));
        expect(page.charts.first.name, isNotEmpty);
        expect(page.charts.first.file, startsWith('http'));
      } finally {
        api.dispose();
      }
    },
    timeout: const Timeout(Duration(seconds: 40)),
  );

  test(
    '搜索接口可用',
    () async {
      final api = PhiraApi();
      try {
        final page = await api.fetchCharts(
          page: 0,
          pageNum: 5,
          search: 'OMG',
          type: PhiraChartType.any,
        );
        expect(page.charts, isNotEmpty);
        final names = page.charts.map((c) => c.name.toLowerCase()).toList();
        expect(names.any((n) => n.contains('omg')), isTrue);
      } finally {
        api.dispose();
      }
    },
    timeout: const Timeout(Duration(seconds: 40)),
  );
}
