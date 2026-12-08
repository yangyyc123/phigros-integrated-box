import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../core/save/save_fetcher.dart';

/// 「获取游戏存档」：Android 端通过 Root / Shizuku 自动读取。
class SaveFetchPage extends StatefulWidget {
  const SaveFetchPage({super.key, required this.state});

  final AppState state;

  @override
  State<SaveFetchPage> createState() => _SaveFetchPageState();
}

class _SaveFetchPageState extends State<SaveFetchPage> {
  Map<String, String> _status = const {};
  SaveFetchResult? _result;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final status = await SaveFetcher.status();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    final result = await SaveFetcher.fetch();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });

    if (result.status == SaveFetchStatus.success && result.content != null) {
      final error = widget.state.importSave(
        result.content!,
        source: '自动获取（${result.source == 'root' ? 'Root' : 'Shizuku'}）',
      );
      if (!mounted) return;
      if (error != null) {
        _snack(error);
      } else {
        _snack('已获取并导入存档');
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _requestPermission() async {
    final granted = await SaveFetcher.requestShizukuPermission();
    if (!mounted) return;
    _snack(granted ? 'Shizuku 已授权' : '未获得 Shizuku 授权');
    await _loadStatus();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rootOk = _status['root'] == 'true';
    final shizuku = _status['shizuku'] ?? 'unknown';

    return Scaffold(
      appBar: AppBar(title: const Text('获取游戏存档')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Phigros 原版没有「导出存档」入口。工具箱会尝试直接读取游戏本地存档，'
                  '需要 Root 或 Shizuku（免 root）权限。',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StatusRow(
                          label: 'Root',
                          ok: rootOk,
                          text: rootOk ? '可用' : '不可用',
                        ),
                        const Divider(height: 18),
                        _StatusRow(
                          label: 'Shizuku',
                          ok: shizuku == 'ready',
                          text: switch (shizuku) {
                            'ready' => '已授权',
                            'no_permission' => '已运行，未授权',
                            'not_running' => '未运行（请先安装并启动 Shizuku）',
                            _ => '未知',
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _loading ? null : _fetch,
                  icon: _loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_for_offline_outlined),
                  label: Text(_loading ? '读取中…' : '自动获取存档'),
                ),
                if (shizuku == 'no_permission') ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _requestPermission,
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('请求 Shizuku 授权'),
                  ),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 14),
                  _ResultCard(result: _result!),
                ],
                const SizedBox(height: 18),
                Text(
                  '手动方式',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '若无法自动读取，可用文件管理器（如 MT 管理器）把下面的文件复制到公共目录，'
                  '再回到成绩页使用「从文件导入」：',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  '/data/data/com.PigeonGames.Phigros/shared_prefs/'
                  'com.PigeonGames.Phigros.v2.playerprefs.xml',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  '提示：Shizuku 需在手机上安装并启动（通过无线调试或 root 启动），'
                  '然后在工具箱中授权；Root 用户可直接自动读取。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.ok,
    required this.text,
  });

  final String label;
  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
        Icon(
          ok ? Icons.check_circle : Icons.cancel_outlined,
          size: 16,
          color: ok ? const Color(0xFF4CC38A) : theme.colorScheme.error,
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final SaveFetchResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, detail) = switch (result.status) {
      SaveFetchStatus.success => (
          '读取成功',
          '来源：${result.source == 'root' ? 'Root' : 'Shizuku'}'
              '${result.path != null ? ' · ${result.path}' : ''}',
        ),
      SaveFetchStatus.unsupported => (
          '当前平台不支持',
          result.message ?? '桌面端请使用「从文件导入」。',
        ),
      SaveFetchStatus.unavailable => (
          '无法读取',
          _unavailableDetail(result),
        ),
      SaveFetchStatus.error => ('读取出错', result.message ?? '未知错误'),
    };

    return Card(
      color: result.status == SaveFetchStatus.success
          ? const Color(0xFF16351F)
          : theme.colorScheme.errorContainer.withValues(alpha: 0.25),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(detail, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  String _unavailableDetail(SaveFetchResult result) {
    switch (result.shizukuState) {
      case 'no_permission':
        return 'Shizuku 已运行但未授权，请点击上方「请求 Shizuku 授权」。';
      case 'not_running':
        return '未检测到 Root 权限，且 Shizuku 未运行。请安装并启动 Shizuku，或使用 Root。';
      default:
        return '未检测到 Root 权限，Shizuku 也不可用。请参考下方手动方式。';
    }
  }
}
