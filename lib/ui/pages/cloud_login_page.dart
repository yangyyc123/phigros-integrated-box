import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app_state.dart';
import '../../core/cloud/cloud_login.dart';
import '../../core/cloud/cloud_save_parser.dart';

/// TapTap 扫码登录 → 拉取云存档列表 → 选择导入。
class CloudLoginPage extends StatefulWidget {
  const CloudLoginPage({super.key, required this.state});

  final AppState state;

  @override
  State<CloudLoginPage> createState() => _CloudLoginPageState();
}

class _CloudLoginPageState extends State<CloudLoginPage> {
  final CloudLoginClient _client = CloudLoginClient();

  TapTapQrCode? _qr;
  List<CloudSaveEntry> _saves = const [];
  String? _error;
  bool _busy = false;
  bool _polling = false;
  Timer? _pollTimer;
  DateTime? _expiresAt;

  @override
  void initState() {
    super.initState();
    _startLogin();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _client.dispose();
    super.dispose();
  }

  Future<void> _startLogin() async {
    _pollTimer?.cancel();
    setState(() {
      _busy = true;
      _error = null;
      _saves = const [];
      _qr = null;
    });
    try {
      final qr = await _client.requestQrCode();
      if (!mounted) return;
      setState(() {
        _qr = qr;
        _busy = false;
        _expiresAt = DateTime.now().add(Duration(seconds: qr.expiresIn));
      });
      _pollTimer = Timer.periodic(
        Duration(seconds: qr.interval.clamp(2, 30)),
        (_) => _poll(),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _busy = false;
      });
    }
  }

  Future<void> _poll() async {
    if (_polling || _qr == null) return;
    final expiresAt = _expiresAt;
    if (expiresAt != null && DateTime.now().isAfter(expiresAt)) {
      _pollTimer?.cancel();
      if (mounted) setState(() => _error = '二维码已过期，请重新获取');
      return;
    }

    _polling = true;
    try {
      final token = await _client.pollToken(_qr!);
      if (token == null) return;
      _pollTimer?.cancel();
      final profile = await _client.fetchProfile(token);
      final session = await _client.login(profile, token);
      final saves = await _client.listSaves(session);
      if (!mounted) return;
      setState(() {
        _saves = saves;
        _qr = null;
        if (saves.isEmpty) _error = '该账号下没有云存档';
      });
    } on Object catch (error) {
      _pollTimer?.cancel();
      if (mounted) setState(() => _error = '$error');
    } finally {
      _polling = false;
    }
  }

  Future<void> _importSave(CloudSaveEntry entry) async {
    setState(() => _busy = true);
    try {
      final bytes = await _client.download(entry.url);
      final save = CloudSaveParser.parse(bytes);
      if (save == null || save.scores.isEmpty) {
        throw '无法解析该云存档';
      }
      widget.state.importCloudScores(
        save.toScores(),
        nickname: save.nickname,
      );
      if (!mounted) return;
      _snack('已导入云存档：${save.scores.length} 条成绩');
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (mounted) setState(() => _error = '导入失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('云存档登录'),
        actions: [
          IconButton(
            tooltip: '重新获取二维码',
            icon: const Icon(Icons.refresh),
            onPressed: _busy ? null : _startLogin,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '使用 TapTap App 扫码登录，直接从云端拉取你的 Phigros 存档。'
                  '登录信息仅用于本次请求，不会保存在本地。',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  Card(
                    color: theme.colorScheme.errorContainer.withValues(
                      alpha: 0.4,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '出错了',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(_error!, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 8),
                          FilledButton.tonal(
                            onPressed: _busy ? null : _startLogin,
                            child: const Text('重新获取二维码'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_qr != null) _buildQrCard(theme),
                if (_busy && _qr == null && _saves.isEmpty && _error == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_saves.isNotEmpty) _buildSaves(theme),
                const SizedBox(height: 12),
                Text(
                  '提示：云存档来自 TapTap / LeanCloud，与本地存档互不影响；'
                  '扫码登录需要网络。',
                  style: theme.textTheme.labelSmall?.copyWith(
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

  Widget _buildQrCard(ThemeData theme) {
    final qr = _qr!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: qr.url,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '用 TapTap App 扫描二维码',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '等待扫码中…（二维码 ${qr.expiresIn} 秒内有效）',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaves(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '云存档（${_saves.length} 个）',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < _saves.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_done_outlined),
                  title: Text(
                    _formatDate(_saves[i].updatedAt),
                    style: theme.textTheme.bodyMedium,
                  ),
                  subtitle: Text(
                    [
                      if (_saves[i].size != null)
                        '${(_saves[i].size! / 1024).toStringAsFixed(1)} KB',
                      if (_saves[i].summary.isNotEmpty) '含完整成绩',
                    ].join(' · '),
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: _busy ? null : () => _importSave(_saves[i]),
                    child: const Text('导入'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDate(DateTime? time) {
    if (time == null) return '未知时间';
    final local = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
