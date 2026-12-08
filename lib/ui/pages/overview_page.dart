import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/import_save_dialog.dart';
import 'evaluator_page.dart';

/// 概览页：rks 总览与 B27 预览；未导入存档时显示引导。
class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key, required this.state, required this.onNavigate});

  final AppState state;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phigros集成箱'),
        actions: [
          if (state.hasSave)
            IconButton(
              tooltip: '重新导入存档',
              icon: const Icon(Icons.upload_file),
              onPressed: () => showImportSaveDialog(context, state),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (state.initializing) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.initError != null) {
            return Center(child: Text(state.initError!));
          }
          if (!state.hasSave) {
            return _EmptyOverview(
              onCreateSave: () => showImportSaveDialog(context, state),
              onNavigate: onNavigate,
            );
          }
          return _SaveOverview(state: state, onNavigate: onNavigate);
        },
      ),
    );
  }
}

class _EmptyOverview extends StatelessWidget {
  const _EmptyOverview({
    required this.onCreateSave,
    required this.onNavigate,
  });

  final VoidCallback onCreateSave;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [
                      kAccent.withValues(alpha: 0.32),
                      kAccentCyan.withValues(alpha: 0.16),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: kAccent.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '把成绩交给工具箱分析',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '导入本地存档后，离线计算 rks（B27 + P3）、查看 B27 列表、'
                      '浏览全曲定数，并随时用计算器推分。',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: onCreateSave,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('导入存档'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () => onNavigate(2),
                          icon: const Icon(Icons.grid_view),
                          label: const Text('先看定数表'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.upload_file,
                      title: '存档解析',
                      text: '支持 playerprefs.xml 与游戏内导出字符串，纯本地解析。',
                      onTap: onCreateSave,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.grid_view,
                      title: '定数表',
                      text: '4.1.0.1 全曲目定数，支持搜索与区间筛选。',
                      onTap: () => onNavigate(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FeatureCard(
                      icon: Icons.calculate,
                      title: '计算器',
                      text: '输入 ACC 算单曲 rks，或反算目标所需 ACC。',
                      onTap: () => onNavigate(3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                '如何导出存档',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              _Step(
                index: '1',
                text: '在游戏内进入「设置 → 其他 → 导出存档」，或找到 '
                    'com.PigeonGames.Phigros.v2.playerprefs.xml 文件。',
              ),
              _Step(index: '2', text: '复制全部内容，回到工具箱点击「导入存档」并粘贴。'),
              _Step(index: '3', text: '解析完成后即可查看 rks、B27 与各类统计。'),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveOverview extends StatelessWidget {
  const _SaveOverview({required this.state, required this.onNavigate});

  final AppState state;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final rks = state.rks!;
    final scores = state.scores;
    final phiCount = scores.where((s) => s.isAllPerfect).length;
    final fcCount = scores.where((s) => s.fullCombo || s.isAllPerfect).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RksCard(
                rks: rks.rks,
                scoreCount: scores.length,
                phiCount: phiCount,
                fcCount: fcCount,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EvaluatorPage(state: state),
                        ),
                      );
                    },
                    icon: const Icon(Icons.analytics_outlined),
                    label: const Text('生成评分报告'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: '平均 ACC',
                      value:
                          '${(scores.isEmpty ? 0 : scores.map((s) => s.accuracy).reduce((a, b) => a + b) / scores.length).toStringAsFixed(2)}%',
                      hint: '全部已游玩成绩',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'φ 成绩',
                      value: '$phiCount',
                      hint: '收歌数量',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'FC 成绩',
                      value: '$fcCount',
                      hint: '含 φ',
                    ),
                  ),
                ],
              ),
              SectionTitle(
                'B27（单曲 rks 前 27）',
                trailing: TextButton(
                  onPressed: () => onNavigate(1),
                  child: const Text('查看全部成绩'),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < rks.top27.length; i++) ...[
                      if (i > 0) const Divider(indent: 12, endIndent: 12),
                      ScoreRow(
                        rank: i + 1,
                        title: rks.top27[i].song.name,
                        subtitle: rks.top27[i].song.composer,
                        difficulty: rks.top27[i].score.difficulty.label,
                        accuracy: rks.top27[i].score.accuracy,
                        score: rks.top27[i].score.score,
                        status: rks.top27[i].score.status,
                        chartConstant: rks.top27[i].chartConstant,
                        rks: rks.top27[i].rks,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RksCard extends StatelessWidget {
  const _RksCard({
    required this.rks,
    required this.scoreCount,
    required this.phiCount,
    required this.fcCount,
  });

  final double rks;
  final int scoreCount;
  final int phiCount;
  final int fcCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [
            kAccent.withValues(alpha: 0.4),
            const Color(0xFF1A1A2E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: kAccent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RANKING SCORE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 2.4,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rks.toStringAsFixed(2),
                    style: const TextStyle(
                      fontSize: 52,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'B27 + P3 规则 · 共 $scoreCount 条成绩',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Text(
                  'φ',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill(text: '$phiCount φ'),
              _Pill(text: '$fcCount FC'),
              _Pill(text: 'B27 ${scoreCount < 27 ? scoreCount : 27} 条'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(height: 10),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.index, required this.text});

  final String index;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
            child: Text(
              index,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
