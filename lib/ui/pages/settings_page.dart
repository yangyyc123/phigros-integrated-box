import 'dart:io' show Platform, Process;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_state.dart';
import '../../core/community/tools.dart';
import '../theme.dart';

/// 「更多」页：社区工具导航 + 设置 / 关于。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('更多')),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final database = state.songDatabase;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '社区工具',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '以下均为社区开源项目，与《Phigros》官方无关。点击可直接跳转仓库、发行版或网页版。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final category in ToolCategory.values) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                        child: Text(
                          category.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      for (final tool in CommunityTools.of(category))
                        _ToolCard(tool: tool),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      '数据',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: [
                          _InfoTile(
                            icon: Icons.library_music,
                            title: '曲库版本',
                            value: '4.1.0.1 · ${database?.length ?? 0} 首',
                          ),
                          const Divider(indent: 16, endIndent: 16),
                          _InfoTile(
                            icon: Icons.download_done,
                            title: '当前存档',
                            value: state.hasSave
                                ? '${state.scores.length} 条成绩 · ${state.saveSourceLabel ?? ''}'
                                : '尚未导入',
                          ),
                          if (state.hasSave) ...[
                            const Divider(indent: 16, endIndent: 16),
                            ListTile(
                              leading: const Icon(Icons.delete_outline),
                              title: const Text('清空当前存档'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                state.clearSave();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('已清空当前存档'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '关于 rks',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '单曲 rks = ((ACC − 55) / 45)² × 定数，ACC < 70 时记 0。',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '个人 rks = 单曲 rks 最高的 27 条之和 + 前 3 条 φ 成绩之和，除以 30'
                              '（3.11.0 起的 B27 + P3 规则）。',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '致谢',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          '感谢 Catrong/phi-plugin（曲库数据）、yt6983138/PhigrosLibraryCSharp'
                          '（存档解密参考）、7aGiven/PhigrosLibrary、TeamFlos/Phira'
                          '（在线谱库 API）以及所有列出的社区工具作者。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '本工具为非官方社区项目，与 Pigeon Games 无关。游戏数据版权归原权利方所有。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Phigros集成箱 · v1.0.0',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: kAccent.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool});

  final CommunityTool tool;

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    var opened = false;
    String? error;

    // Windows 优先直接用系统 Shell 打开，避免插件在部分环境下无响应。
    if (Platform.isWindows) {
      try {
        await Process.start(
          'cmd',
          <String>['/c', 'start', '', url],
          runInShell: true,
        );
        opened = true;
      } on Object catch (e) {
        error = '$e';
      }
    }

    if (!opened && uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!opened) {
          opened = await launchUrl(uri);
        }
      } on Object catch (e) {
        error ??= '$e';
      }
    }

    if (!opened) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '无法自动打开浏览器${error != null ? '（$error）' : ''}，已复制链接：$url',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    tool.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (tool.latestVersion != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    tool.latestVersion!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (tool.archived) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '已归档',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tool.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (tool.platforms.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final platform in tool.platforms)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        platform,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _open(context, tool.repoUrl),
                  icon: const Icon(Icons.code, size: 15),
                  label: const Text('仓库'),
                ),
                if (tool.releaseUrl != null)
                  TextButton.icon(
                    onPressed: () => _open(context, tool.releaseUrl!),
                    icon: const Icon(Icons.download, size: 15),
                    label: const Text('发行版'),
                  ),
                if (tool.webUrl != null)
                  TextButton.icon(
                    onPressed: () => _open(context, tool.webUrl!),
                    icon: const Icon(Icons.public, size: 15),
                    label: const Text('网页版'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: Text(
        value,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
