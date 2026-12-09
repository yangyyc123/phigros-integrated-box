import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../core/chart/chart_library.dart';
import '../../core/phira/chart_package.dart';
import '../../core/phira/phira_api.dart';
import '../../core/phira/phira_chart.dart';
import '../widgets/page_route.dart';
import 'chart_player_page.dart';

/// Phira 在线谱库浏览器。
///
/// 通过 Phira 公开 API 浏览谱面列表；选中谱面后可直接下载 PEZ 并解析查看。
/// 仅为个人浏览用途，不重新分发谱面内容。
class PhiraLibraryPage extends StatefulWidget {
  const PhiraLibraryPage({super.key, required this.state});

  final AppState state;

  @override
  State<PhiraLibraryPage> createState() => _PhiraLibraryPageState();
}

class _PhiraLibraryPageState extends State<PhiraLibraryPage> {
  final PhiraApi _api = PhiraApi();
  final TextEditingController _search = TextEditingController();
  final List<PhiraChart> _charts = [];

  int _total = 0;
  int _page = 0;
  bool _loading = false;
  String? _error;
  PhiraChartType _type = PhiraChartType.any;
  String? _order;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _api.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
        _charts.clear();
        _total = 0;
      }
    });
    try {
      final result = await _api.fetchCharts(
        page: _page,
        pageNum: 20,
        search: _search.text,
        order: _order,
        type: _type,
      );
      if (!mounted) return;
      setState(() {
        _charts.addAll(result.charts);
        _total = result.count;
        _page += 1;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetail(PhiraChart chart) async {
    final picked = await showModalBottomSheet<LoadedChart>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _PhiraChartDetail(api: _api, chart: chart),
    );
    if (picked != null && mounted) {
      Navigator.of(context).pop(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phira 在线谱库'),
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: () => _load(reset: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(reset: true),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 18),
                      hintText: '搜索曲名 / 谱师 / 作曲',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        onPressed: () => _load(reset: true),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final type in PhiraChartType.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(type.label),
                            selected: _type == type,
                            onSelected: (_) {
                              setState(() => _type = type);
                              _load(reset: true);
                            },
                            showCheckmark: false,
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: DropdownButton<String?>(
                    value: _order,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('默认排序')),
                      DropdownMenuItem(value: 'rating', child: Text('按评分')),
                    ],
                    onChanged: (value) {
                      setState(() => _order = value);
                      _load(reset: true);
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Row(
              children: [
                Text(
                  _total > 0 ? '共 $_total 张谱面' : '加载中…',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  '内容来自 Phira 社区',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(theme)),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_charts.isEmpty) {
      if (_loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (_error != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _load(reset: true),
                child: const Text('重试'),
              ),
            ],
          ),
        );
      }
      return const Center(child: Text('没有找到谱面'));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      itemCount: _charts.length + 1,
      itemBuilder: (context, index) {
        if (index == _charts.length) {
          return _Footer(
            loading: _loading,
            hasMore: _charts.length < _total,
            onLoadMore: () => _load(),
            error: _error,
          );
        }
        final chart = _charts[index];
        return _PhiraChartCard(chart: chart, onTap: () => _openDetail(chart));
      },
    );
  }
}

class _PhiraChartCard extends StatelessWidget {
  const _PhiraChartCard({required this.chart, required this.onTap});

  final PhiraChart chart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: chart.illustration.isNotEmpty
                      ? Image.network(
                          chart.illustration,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _CoverPlaceholder(theme: theme),
                        )
                      : _CoverPlaceholder(theme: theme),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chart.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${chart.level} · ${chart.charter}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (chart.rating != null)
                          '评分 ${chart.rating!.toStringAsFixed(2)}',
                        if (chart.ratingCount > 0) '（${chart.ratingCount}）',
                        chart.statusLabel,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    chart.difficulty.toStringAsFixed(1),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '定数',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: theme.colorScheme.primary.withValues(alpha: 0.12),
      child: Icon(
        Icons.music_note,
        color: theme.colorScheme.primary.withValues(alpha: 0.6),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.loading,
    required this.hasMore,
    required this.onLoadMore,
    required this.error,
  });

  final bool loading;
  final bool hasMore;
  final VoidCallback onLoadMore;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              error!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
            ),
            TextButton(onPressed: onLoadMore, child: const Text('重试')),
          ],
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Text(
            '已经到底了',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: FilledButton.tonal(
          onPressed: onLoadMore,
          child: const Text('加载更多'),
        ),
      ),
    );
  }
}

/// 谱面详情弹窗：展示元信息并提供「下载并查看谱面」。
class _PhiraChartDetail extends StatefulWidget {
  const _PhiraChartDetail({required this.api, required this.chart});

  final PhiraApi api;
  final PhiraChart chart;

  @override
  State<_PhiraChartDetail> createState() => _PhiraChartDetailState();
}

class _PhiraChartDetailState extends State<_PhiraChartDetail> {
  bool _downloading = false;
  String? _error;

  Future<void> _downloadAndView() async {
    setState(() {
      _downloading = true;
      _error = null;
    });
    try {
      final bytes = await widget.api.download(widget.chart.file);
      final parsed = ChartPackage.parseWithJson(bytes);
      if (!mounted) return;
      if (parsed == null) {
        setState(() {
          _downloading = false;
          _error = '无法解析该谱面包（可能包含暂不支持的格式）';
        });
        return;
      }
      final chart = parsed.chart;
      final saved = await ChartLibrary.save(
        chart,
        parsed.json,
        audio: parsed.audio,
        audioName: parsed.audioName,
        cover: parsed.cover,
        coverName: parsed.coverName,
      );
      final loaded = await ChartLibrary.load(saved);
      if (!mounted) return;
      if (loaded == null) {
        setState(() {
          _downloading = false;
          _error = '保存谱面失败';
        });
        return;
      }
      await Navigator.of(context).push(
        FadeSlidePageRoute<void>(
          builder: (_) => ChartPlayerPage(
            chart: loaded.chart,
            audioPath: loaded.audioPath,
            coverPath: loaded.coverPath,
          ),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(loaded);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = '下载失败：$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chart = widget.chart;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: chart.illustration.isNotEmpty
                      ? Image.network(
                          chart.illustration,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _CoverPlaceholder(theme: theme),
                        )
                      : _CoverPlaceholder(theme: theme),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chart.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${chart.level} · 定数 ${chart.difficulty.toStringAsFixed(1)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _InfoRow(label: '谱师', value: chart.charter),
          _InfoRow(label: '作曲', value: chart.composer),
          if (chart.illustrator.isNotEmpty)
            _InfoRow(label: '画师', value: chart.illustrator),
          _InfoRow(
            label: '评分',
            value: chart.rating == null
                ? '暂无'
                : '${chart.rating!.toStringAsFixed(2)}（${chart.ratingCount} 人）',
          ),
          _InfoRow(label: '状态', value: chart.statusLabel),
          if (chart.tags.isNotEmpty)
            _InfoRow(label: '标签', value: chart.tags.join('、')),
          if (chart.description != null && chart.description!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              chart.description!,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _downloading ? null : _downloadAndView,
                  icon: _downloading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download),
                  label: Text(_downloading ? '下载中…' : '下载并查看谱面'),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '谱面由 Phira 社区用户创作，仅限个人查看与练习使用。',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}
