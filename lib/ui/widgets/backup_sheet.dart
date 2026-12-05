import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../core/backup/backup_store.dart';

/// 打开「本地备份」面板。
Future<void> showBackupSheet(BuildContext context, AppState state) async {
  await state.loadBackups();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _BackupSheet(state: state),
  );
}

class _BackupSheet extends StatefulWidget {
  const _BackupSheet({required this.state});

  final AppState state;

  @override
  State<_BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<_BackupSheet> {
  bool _busy = false;
  String _directory = '';

  @override
  void initState() {
    super.initState();
    _loadDirectory();
  }

  Future<void> _loadDirectory() async {
    final dir = await widget.state.backupDirectory();
    if (mounted) setState(() => _directory = dir);
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    final error = await widget.state.createBackup();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      _snack(error);
    } else {
      _snack('已创建备份');
    }
  }

  Future<void> _restore(SaveBackup backup) async {
    final error = widget.state.restoreBackup(backup);
    if (!mounted) return;
    if (error != null) {
      _snack(error);
    } else {
      _snack('已恢复备份：${backup.label}');
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete(SaveBackup backup) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除备份？'),
        content: Text('将删除「${backup.label}」，此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await widget.state.deleteBackup(backup.id);
      if (mounted) setState(() {});
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final backups = widget.state.backups;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '本地备份',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _create,
                    icon: _busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined, size: 16),
                    label: Text(_busy ? '备份中…' : '备份当前存档'),
                  ),
                ],
              ),
              if (_directory.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '存储位置：$_directory',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (backups.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 40,
                        color: theme.colorScheme.primary.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '还没有备份',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '导入存档后点击「备份当前存档」即可保存一份本地副本。',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: backups.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final backup = backups[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.backup_outlined),
                        title: Text(backup.label),
                        subtitle: Text(
                          '${backup.scoreCount} 条成绩'
                          '${backup.source != null ? ' · ${backup.source}' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '恢复',
                              icon: const Icon(Icons.restore),
                              onPressed: () => _restore(backup),
                            ),
                            IconButton(
                              tooltip: '删除',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(backup),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                '备份仅保存在本机应用目录，不会上传。恢复前会覆盖当前导入的存档。',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
