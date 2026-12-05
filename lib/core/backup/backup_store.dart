import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 一份本地存档备份。
class SaveBackup {
  const SaveBackup({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.rawText,
    required this.scoreCount,
    this.source,
  });

  final String id;
  final String label;
  final DateTime createdAt;

  /// 导入时的原始存档文本（XML 或游戏导出字符串）。
  final String rawText;
  final int scoreCount;
  final String? source;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
        'rawText': rawText,
        'scoreCount': scoreCount,
        'source': source,
      };

  factory SaveBackup.fromJson(Map<String, dynamic> json) => SaveBackup(
        id: json['id'] as String,
        label: json['label'] as String? ?? '备份',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        rawText: json['rawText'] as String? ?? '',
        scoreCount: (json['scoreCount'] as num?)?.toInt() ?? 0,
        source: json['source'] as String?,
      );
}

/// 备份存储：应用文档目录下的 `backups/`，每份备份一个 JSON 文件。
class BackupStore {
  BackupStore._();

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}phigros_toolbox'
      '${Platform.pathSeparator}backups',
    );
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 列出全部备份，按时间倒序。
  static Future<List<SaveBackup>> list() async {
    try {
      final dir = await _dir();
      final backups = <SaveBackup>[];
      for (final entity in dir.listSync()) {
        if (entity is! File || !entity.path.endsWith('.json')) continue;
        try {
          final json = jsonDecode(entity.readAsStringSync());
          if (json is Map<String, dynamic>) {
            backups.add(SaveBackup.fromJson(json));
          }
        } on Object {
          // 跳过损坏的备份文件。
        }
      }
      backups.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return backups;
    } on Object {
      return const [];
    }
  }

  /// 新建备份，返回备份对象。
  static Future<SaveBackup> create({
    required String rawText,
    required int scoreCount,
    String? source,
    String? label,
  }) async {
    final now = DateTime.now();
    final id = '${now.millisecondsSinceEpoch}';
    final backup = SaveBackup(
      id: id,
      label: label?.trim().isNotEmpty == true ? label!.trim() : _defaultLabel(now),
      createdAt: now,
      rawText: rawText,
      scoreCount: scoreCount,
      source: source,
    );
    final dir = await _dir();
    final file = File('${dir.path}${Platform.pathSeparator}$id.json');
    await file.writeAsString(jsonEncode(backup.toJson()));
    return backup;
  }

  /// 删除备份。
  static Future<void> delete(String id) async {
    try {
      final dir = await _dir();
      final file = File('${dir.path}${Platform.pathSeparator}$id.json');
      if (file.existsSync()) await file.delete();
    } on Object {
      // 忽略删除失败。
    }
  }

  /// 备份目录路径（用于界面展示）。
  static Future<String> directoryPath() async {
    try {
      return (await _dir()).path;
    } on Object {
      return '';
    }
  }

  static String _defaultLabel(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }
}
