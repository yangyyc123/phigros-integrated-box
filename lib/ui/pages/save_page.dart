import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../core/data/song.dart';
import '../../core/save/save_fetcher.dart';
import '../theme.dart';
import '../widgets/backup_sheet.dart';
import '../widgets/common.dart';
import '../widgets/import_save_dialog.dart';
import '../widgets/page_route.dart';
import 'save_fetch_page.dart';

/// 成绩页：导入、导出、备份、搜索与筛选。
class SavePage extends StatefulWidget {
  const SavePage({super.key, required this.state});

  final AppState state;

  @override
  State<SavePage> createState() => _SavePageState();
}

class _SavePageState extends State<SavePage> {
  final TextEditingController _search = TextEditingController();
  Difficulty? _filter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('成绩'),
        actions: [
          if (SaveFetcher.isAndroid)
            IconButton(
              tooltip: '自动获取游戏存档',
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  FadeSlidePageRoute<void>(
                    builder: (_) => SaveFetchPage(state: widget.state),
                  ),
                );
              },
            ),
          IconButton(
            tooltip: '从文件导入存档',
            icon: const Icon(Icons.folder_open),
            onPressed: _importFromFile,
          ),
          if (widget.state.hasSave) ...[
            IconButton(
              tooltip: '重新粘贴导入',
              icon: const Icon(Icons.upload_file),
              onPressed: () => showImportSaveDialog(context, widget.state),
            ),
            IconButton(
              tooltip: '清空存档',
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmClear,
            ),
          ],
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final state = widget.state;
          if (state.initializing) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!state.hasSave) {
            return _EmptySave(
              onImport: () => showImportSaveDialog(context, state),
              onImportFile: _importFromFile,
            );
          }
          return _buildList(context, state);
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, AppState state) {
    final rks = state.rks!;
    final query = _search.text.trim().toLowerCase();

    bool matches(RankedScoreLike entry) =>
        (_filter == null || entry.difficulty == _filter) &&
        (query.isEmpty ||
            entry.name.toLowerCase().contains(query) ||
            entry.subtitle.toLowerCase().contains(query));

    final ranked = rks.ranked
        .where((e) => matches(RankedScoreLike(
              name: e.song.name,
              subtitle: e.song.composer,
              difficulty: e.score.difficulty,
            )))
        .toList();
    final unmatched = rks.unmatched
        .where((s) => _filter == null || s.difficulty == _filter)
        .toList();

    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: _exportSave,
                icon: const Icon(Icons.download, size: 16),
                label: const Text('导出存档'),
              ),
              OutlinedButton.icon(
                onPressed: _createBackup,
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('备份'),
              ),
              OutlinedButton.icon(
                onPressed: () => showBackupSheet(context, state),
                icon: const Icon(Icons.inventory_2_outlined, size: 16),
                label: const Text('备份列表'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search, size: 18),
                    hintText: '搜索曲名 / 作者',
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _filterChip('全部', null),
              for (final d in Difficulty.values) _filterChip(d.label, d),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ranked.isEmpty && unmatched.isEmpty
              ? const Center(child: Text('没有匹配的成绩'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: ranked.length + unmatched.length,
                  separatorBuilder: (_, _) =>
                      const Divider(indent: 12, endIndent: 12, height: 1),
                  itemBuilder: (context, index) {
                    if (index < ranked.length) {
                      final entry = ranked[index];
                      return ScoreRow(
                        rank: index + 1,
                        title: entry.song.name,
                        subtitle: entry.song.composer,
                        difficulty: entry.score.difficulty.label,
                        accuracy: entry.score.accuracy,
                        score: entry.score.score,
                        status: entry.score.status,
                        chartConstant: entry.chartConstant,
                        rks: entry.rks,
                      );
                    }
                    final score = unmatched[index - ranked.length];
                    return ScoreRow(
                      title: score.songId,
                      difficulty: score.difficulty.label,
                      accuracy: score.accuracy,
                      score: score.score,
                      status: score.status,
                      subtitle: '曲库中未找到该曲目',
                    );
                  },
                ),
        ),
        if (unmatched.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              '有 ${unmatched.length} 条成绩未匹配到曲库（可能是新曲数据未更新）',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }

  Widget _filterChip(String label, Difficulty? difficulty) {
    final selected = _filter == difficulty;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = difficulty),
        selectedColor: kAccent.withValues(alpha: 0.25),
        showCheckmark: false,
      ),
    );
  }

  Future<void> _importFromFile() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Phigros 存档',
            extensions: ['xml', 'txt'],
            mimeTypes: ['text/xml', 'application/xml', 'text/plain'],
          ),
        ],
      );
      if (file == null) return;
      final text = await file.readAsString();
      if (!mounted) return;
      final error = widget.state.importSave(text, source: '文件 ${file.name}');
      if (error != null) _snack(error);
    } on Object catch (error) {
      _snack('读取文件失败：$error');
    }
  }

  Future<void> _exportSave() async {
    try {
      final xml = widget.state.exportXml();
      final controller = TextEditingController(text: xml);
      await showDialog<void>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('导出存档'),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '已按游戏本地存档格式（加密 XML）生成，可复制或保存为 .xml 文件，'
                    '用于备份或手动放回游戏存档目录。',
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    maxLines: 8,
                    readOnly: true,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: xml));
                  _snack('已复制到剪贴板');
                },
                child: const Text('复制'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _saveToFile(xml);
                },
                child: const Text('保存为文件'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );
      controller.dispose();
    } on Object catch (error) {
      _snack('$error');
    }
  }

  Future<void> _saveToFile(String xml) async {
    try {
      final location = await getSaveLocation(
        suggestedName: 'playerprefs.xml',
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'XML 存档',
            extensions: ['xml'],
            mimeTypes: ['text/xml'],
          ),
        ],
      );
      if (location == null) return;
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(xml)),
        name: 'playerprefs.xml',
        mimeType: 'text/xml',
      );
      await file.saveTo(location.path);
      _snack('已保存：${location.path}');
    } on Object catch (error) {
      _snack('保存失败：$error（可改用「复制」）');
    }
  }

  Future<void> _createBackup() async {
    final error = await widget.state.createBackup();
    _snack(error ?? '已创建备份');
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空存档？'),
        content: const Text('将移除当前导入的成绩数据（不影响本机任何其他内容）。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      widget.state.clearSave();
    }
  }
}

/// 用于过滤的轻量结构。
class RankedScoreLike {
  const RankedScoreLike({
    required this.name,
    required this.subtitle,
    required this.difficulty,
  });

  final String name;
  final String subtitle;
  final Difficulty difficulty;
}

class _EmptySave extends StatelessWidget {
  const _EmptySave({required this.onImport, required this.onImportFile});

  final VoidCallback onImport;
  final VoidCallback onImportFile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.list_alt,
              size: 56,
              color: theme.colorScheme.primary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text('还没有导入存档', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              '可以粘贴存档内容，或直接选择 playerprefs.xml 文件。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: onImport,
                  icon: const Icon(Icons.content_paste),
                  label: const Text('粘贴导入'),
                ),
                OutlinedButton.icon(
                  onPressed: onImportFile,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('选择文件'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
