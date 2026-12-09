import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/chart/chart.dart';
import '../pages/chart_player_page.dart';
import 'common.dart';
import 'page_route.dart';

/// 谱面详情视图（统计 + 音符分布），供本地谱面页与在线谱库共用。
class ChartDetailView extends StatelessWidget {
  const ChartDetailView({
    super.key,
    required this.chart,
    this.trailing,
    this.noteTip = '横轴为相对时间，纵轴为 positionX（音符相对判定线的水平位置）。',
    this.audioPath,
    this.coverPath,
  });

  final PhigrosChart chart;
  final Widget? trailing;
  final String noteTip;
  final String? audioPath;
  final String? coverPath;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (minBpm, maxBpm) = chart.bpmRange;
    final typeCounts = chart.noteTypeCounts;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      chart.title ?? '未命名谱面',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              if (chart.composer != null || chart.charter != null)
                Text(
                  [
                    if (chart.composer != null) chart.composer!,
                    if (chart.difficulty != null) chart.difficulty!,
                    if (chart.charter != null) '谱师 ${chart.charter}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: '物量',
                      value: '${chart.noteCount}',
                      hint: '音符总数',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: '判定线',
                      value: '${chart.judgeLineCount}',
                      hint: '条',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'BPM',
                      value: minBpm == maxBpm
                          ? minBpm.toStringAsFixed(0)
                          : '${minBpm.toStringAsFixed(0)}–${maxBpm.toStringAsFixed(0)}',
                      hint: '范围',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: '时长',
                      value: '${chart.durationSeconds.toStringAsFixed(1)}s',
                      hint: '估算',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in NoteType.values)
                    Chip(
                      label: Text('${type.label} ${typeCounts[type] ?? 0}'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      FadeSlidePageRoute<void>(
                        builder: (_) => ChartPlayerPage(
                          chart: chart,
                          audioPath: audioPath,
                          coverPath: coverPath,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('回放预览'),
                ),
              ),
              const SectionTitle('音符分布（时间 × 位置）'),
              Card(
                child: SizedBox(
                  height: 320,
                  child: CustomPaint(
                    painter: ChartScatterPainter(chart),
                    size: Size.infinite,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                noteTip,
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

/// 谱面音符散点图绘制器。
class ChartScatterPainter extends CustomPainter {
  ChartScatterPainter(this.chart);

  final PhigrosChart chart;

  static const _typeColors = <NoteType, Color>{
    NoteType.tap: Color(0xFF22E0FF),
    NoteType.drag: Color(0xFFFFC145),
    NoteType.hold: Color(0xFFFF4D8D),
    NoteType.flick: Color(0xFFB388FF),
  };

  @override
  void paint(Canvas canvas, Size size) {
    const padding = 10.0;
    final width = size.width - padding * 2;
    final height = size.height - padding * 2;
    if (width <= 0 || height <= 0) return;

    final background = Paint()
      ..color = const Color(0xFF111118)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      background,
    );

    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 0; i <= 8; i++) {
      final x = padding + width * i / 8;
      canvas.drawLine(Offset(x, padding), Offset(x, padding + height), grid);
    }
    for (var i = 0; i <= 4; i++) {
      final y = padding + height * i / 4;
      canvas.drawLine(Offset(padding, y), Offset(padding + width, y), grid);
    }

    final maxTime = chart.judgeLines.fold<int>(
      0,
      (max, line) => math.max(max, line.lastTime),
    );
    final timeSpan = math.max(maxTime, 1);
    final paint = Paint()..style = PaintingStyle.fill;
    final notes = chart.allNotes;
    // 大谱面时抽样，避免绘制过多点。
    final step = math.max(1, notes.length ~/ 4000);
    for (var i = 0; i < notes.length; i += step) {
      final note = notes[i];
      final x = padding + width * (note.time / timeSpan).clamp(0.0, 1.0);
      final y = padding +
          height * (1 - ((note.positionX + 1) / 2).clamp(0.0, 1.0));
      paint.color = _typeColors[note.type] ?? Colors.white;
      canvas.drawCircle(
        Offset(x, y),
        note.type == NoteType.hold ? 2.2 : 1.6,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ChartScatterPainter oldDelegate) => true;
}
