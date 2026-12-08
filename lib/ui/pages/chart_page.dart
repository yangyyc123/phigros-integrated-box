import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/chart/chart.dart';
import '../../core/chart/rpe_parser.dart';
import '../widgets/chart_detail.dart';
import '../widgets/page_route.dart';
import 'phira_library_page.dart';

/// 谱面查看页：导入本地谱面 JSON，或从 Phira 在线谱库选择。
class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.state});

  final AppState state;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  PhigrosChart? _chart;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('谱面查看'),
        actions: [
          IconButton(
            tooltip: 'Phira 在线谱库',
            icon: const Icon(Icons.travel_explore),
            onPressed: _openLibrary,
          ),
          IconButton(
            tooltip: '导入谱面 JSON',
            icon: const Icon(Icons.add),
            onPressed: _importChart,
          ),
        ],
      ),
      body: _chart == null
          ? _empty()
          : ChartDetailView(
              chart: _chart!,
              trailing: TextButton.icon(
                onPressed: _importChart,
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: const Text('换一个'),
              ),
            ),
    );
  }

  Future<void> _openLibrary() async {
    final chart = await Navigator.of(context).push<PhigrosChart>(
      FadeSlidePageRoute<PhigrosChart>(
        builder: (_) => PhiraLibraryPage(state: widget.state),
      ),
    );
    if (chart != null && mounted) {
      setState(() {
        _chart = chart;
        _error = null;
      });
    }
  }

  Widget _empty() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.piano,
              size: 56,
              color: theme.colorScheme.primary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text('查看谱面', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            SizedBox(
              width: 440,
              child: Text(
                '可以从 Phira 在线谱库直接选择一张谱面查看，'
                '或导入本地谱面 JSON（官方 / RPE / Phira 格式）。',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _openLibrary,
                  icon: const Icon(Icons.travel_explore),
                  label: const Text('浏览 Phira 在线谱库'),
                ),
                OutlinedButton.icon(
                  onPressed: _importChart,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('导入本地 JSON'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _importChart() async {
    final controller = TextEditingController();
    String? error;
    final loaded = await showDialog<PhigrosChart>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('导入谱面 JSON'),
              content: SizedBox(
                width: 560,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '粘贴谱面 JSON 文本，或从剪贴板读取。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      minLines: 6,
                      maxLines: 10,
                      style: const TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        hintText:
                            '{"formatVersion":3,"offset":0,"judgeLineList":[...]}',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final data = await Clipboard.getData(
                              Clipboard.kTextPlain,
                            );
                            if (data?.text != null) {
                              controller.text = data!.text!;
                            }
                          },
                          icon: const Icon(Icons.content_paste, size: 16),
                          label: const Text('从剪贴板粘贴'),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('取消'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () {
                            try {
                              final json = jsonDecode(controller.text);
                              if (json is! Map<String, dynamic>) {
                                throw const FormatException('根节点不是 JSON 对象');
                              }
                              Navigator.of(context).pop(
                                _parseChart(json),
                              );
                            } on Object catch (e) {
                              setState(() => error = '解析失败：$e');
                            }
                          },
                          child: const Text('解析'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    controller.dispose();
    if (loaded != null) {
      setState(() {
        _chart = loaded;
        _error = null;
      });
    }
  }

  /// 同时支持 RPE 与官方格式。
  static PhigrosChart _parseChart(Map<String, dynamic> json) {
    return RpeParser.tryParse(json) ?? PhigrosChart.fromJson(json);
  }
}
