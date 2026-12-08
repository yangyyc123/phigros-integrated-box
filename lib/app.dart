import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'ui/app_shell.dart';
import 'ui/theme.dart';

/// 应用根组件：初始化状态、装配主题与主框架。
class PhigrosToolboxApp extends StatefulWidget {
  const PhigrosToolboxApp({super.key});

  @override
  State<PhigrosToolboxApp> createState() => _PhigrosToolboxAppState();
}

class _PhigrosToolboxAppState extends State<PhigrosToolboxApp> {
  final AppState _state = AppState();

  @override
  void initState() {
    super.initState();
    _state.initialize();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Phigros集成箱',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.light,
      home: AppShell(state: _state),
    );
  }
}
