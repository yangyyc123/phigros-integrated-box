import 'package:flutter_test/flutter_test.dart';

import 'package:phigros_toolbox/app.dart';

void main() {
  testWidgets('应用可以启动并显示主导航', (tester) async {
    await tester.pumpWidget(const PhigrosToolboxApp());
    // 等待曲库异步加载完成。
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('概览'), findsWidgets);
    expect(find.text('成绩'), findsWidgets);
    expect(find.text('定数表'), findsWidgets);
    expect(find.text('计算器'), findsWidgets);
  });
}
