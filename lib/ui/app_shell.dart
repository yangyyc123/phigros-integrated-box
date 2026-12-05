import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'pages/calculator_page.dart';
import 'pages/chart_page.dart';
import 'pages/constant_page.dart';
import 'pages/overview_page.dart';
import 'pages/save_page.dart';
import 'pages/settings_page.dart';

/// 应用主框架：宽屏用侧边导航，窄屏用底部导航。
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.state});

  final AppState state;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _destinations = <_Destination>[
    _Destination(Icons.space_dashboard_outlined, Icons.space_dashboard, '概览'),
    _Destination(Icons.list_alt_outlined, Icons.list_alt, '成绩'),
    _Destination(Icons.grid_view_outlined, Icons.grid_view, '定数表'),
    _Destination(Icons.calculate_outlined, Icons.calculate, '计算器'),
    _Destination(Icons.piano_outlined, Icons.piano, '谱面'),
    _Destination(Icons.settings_outlined, Icons.settings, '设置'),
  ];

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pages = <Widget>[
      OverviewPage(state: state, onNavigate: (i) => setState(() => _index = i)),
      SavePage(state: state),
      ConstantPage(state: state),
      CalculatorPage(state: state),
      ChartPage(state: state),
      SettingsPage(state: state),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  leading: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: _Logo(),
                  ),
                  destinations: [
                    for (final destination in _destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(index: _index, children: pages),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final destination in _destinations)
                NavigationDestination(
                  icon: Icon(destination.icon),
                  selectedIcon: Icon(destination.selectedIcon),
                  label: destination.label,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Destination {
  const _Destination(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8A5CFF), Color(0xFF22E0FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: const Text(
        'φ',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
