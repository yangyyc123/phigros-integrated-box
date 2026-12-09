import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/chart/chart.dart';
import '../../core/chart/chart_library.dart';
import '../../core/chart/rpe_parser.dart';
import '../widgets/chart_detail.dart';
import '../widgets/page_route.dart';
import 'phira_library_page.dart';

/// 谱面查看页：导入本地谱面 JSON、打开已保存的谱面，或从 Phira 在线谱库选择。
class ChartPage extends StatefulWidget {
  const ChartPage({super.key, required this.state});

  final AppState state;

  @override
  State<ChartPage> createState() => _ChartPageState();
}

class _ChartPageState extends State<ChartPage> {
  PhigrosChart? _chart;
  LoadedChart? _loaded;
  String? _error;
  List<SavedChartInfo> _saved = const [];

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  Future<void> _refreshSaved() async {
    final saved = await ChartLibrary.list();
    if (!mounted) return;
    setState(() => _saved = saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('谱面查看'),
        actions: [
          IconButton(
            tooltip: '本地谱面库',
            icon: const Icon(Icons.folder_open),
            onPressed: _openSavedLibrary,
          ),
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
              audioPath: _loaded?.audioPath,
              coverPath: _loaded?.coverPath,
              trailing: TextButton.icon(
                onPressed: _importChart,
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: const Text('换一个'),
              ),
            ),
    );
  }

  Future<void> _openLibrary() async {
    final loaded = await Navigator.of(context).push<LoadedChart>(
      FadeSlidePageRoute<LoadedChart>(
        builder: (_) => PhiraLibraryPage(state: widget.state),
      ),
    );
    if (loaded != null && mounted) {
      setState(() {
        _chart = loaded.chart;
        _loaded = loaded;
        _error = null;
      });
      await _refreshSaved();
    }
  }

  Future<void> _openSavedLibrary() async {
    await _refreshSaved();
    if (!mounted) return;
    final picked = await showDialog<SavedChartInfo>(
      context: context,
      builder: (_) => _SavedChartsDialog(saved: _saved),
    );
    if (picked == null || !mounted) return;
    final loaded = await ChartLibrary.load(picked);
    if (!mounted) return;
    if (loaded == null) {
      setState(() => _error = '无法读取该谱面文件');
      return;
    }
    setState(() {
      _chart = loaded.chart;
      _loaded = loaded;
      _error = null;
    });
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
                '可以从 Phira 在线谱库直接选择一张谱面查看/回放，'
                '或打开本地谱面库、导入本地谱面 JSON（官方 / RPE / Phira 格式）。',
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
                  onPressed: _openSavedLibrary,
                  icon: const Icon(Icons.folder_open),
                  label: Text('本地谱面库（${_saved.length}）'),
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

/// 本地谱面库对话框。
class _SavedChartsDialog extends StatefulWidget {
  const _SavedChartsDialog({required this.saved});

  final List<SavedChartInfo> saved;

  @override
  State<_SavedChartsDialog> createState() => _SavedChartsDialogState();
}

class _SavedChartsDialogState extends State<_SavedChartsDialog> {
  late final List<SavedChartInfo> _items = List.of(widget.saved);

  static String _formatDate(DateTime time) {
    final local = time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Future<void> _delete(SavedChartInfo info) async {
    await ChartLibrary.delete(info);
    if (!mounted) return;
    setState(() => _items.removeWhere((item) => item.id == info.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('本地谱面库'),
      content: SizedBox(
        width: 540,
        height: 400,
        child: _items.isEmpty
            ? Center(
                child: Text(
                  '还没有保存的谱面。\n从在线谱库下载后会自动保存到这里。',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            : ListView.separated(
                itemCount: _items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return ListTile(
                    leading: const Icon(Icons.piano_outlined),
                    title: Text(item.title),
                    subtitle: Text(
                      '${item.noteCount} 音符 · ${_formatDate(item.savedAt)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(item),
                          child: const Text('打开'),
                        ),
                        IconButton(
                          tooltip: '删除',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => _delete(item),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
