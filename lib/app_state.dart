import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'core/backup/backup_store.dart';
import 'core/data/score.dart';
import 'core/data/song_database.dart';
import 'core/rks/rks_calculator.dart';
import 'core/save/local_save_exporter.dart';
import 'core/save/local_save_parser.dart';
import 'core/save/save_cache.dart';
import 'core/update/update_checker.dart';

/// 应用全局状态：曲库、当前导入的成绩、rks 结果与本地备份。
class AppState extends ChangeNotifier {
  SongDatabase? _songDatabase;
  bool _initializing = true;
  String? _initError;
  List<Score> _scores = const [];
  RksResult? _rks;
  String? _saveSourceLabel;

  /// 导入时的原始存档文本，用于备份与导出。
  String? _rawText;

  /// 非成绩条目（如 playerID），导出时一并写回。
  Map<String, String> _otherEntries = const {};
  List<SaveBackup> _backups = const [];
  AppUpdate? _availableUpdate;
  bool _checkingUpdate = false;

  SongDatabase? get songDatabase => _songDatabase;
  bool get initializing => _initializing;
  String? get initError => _initError;
  List<Score> get scores => _scores;
  RksResult? get rks => _rks;
  bool get hasSave => _scores.isNotEmpty;
  String? get saveSourceLabel => _saveSourceLabel;
  String? get rawText => _rawText;
  Map<String, String> get otherEntries => _otherEntries;
  List<SaveBackup> get backups => _backups;
  AppUpdate? get availableUpdate => _availableUpdate;
  bool get checkingUpdate => _checkingUpdate;

  Future<void> initialize() async {
    try {
      final text = await rootBundle.loadString('assets/data/songdata.json');
      final json = jsonDecode(text) as Map<String, dynamic>;
      _songDatabase = SongDatabase.fromJson(json);
    } on Object catch (error) {
      _initError = '曲库加载失败：$error';
    }
    // 恢复上次导入的存档，避免重启后丢失。
    final database = _songDatabase;
    if (database != null) {
      final cached = await SaveCache.load();
      if (cached != null) {
        _scores = List.unmodifiable(cached.scores);
        _rks = calculateRks(_scores, database);
        _saveSourceLabel = cached.source ?? '本地缓存';
        _rawText = cached.rawText;
        _otherEntries = cached.otherEntries;
      }
    }
    _initializing = false;
    notifyListeners();
    unawaited(checkForUpdates());
  }

  /// 检查 GitHub Releases 更新（失败静默）。
  Future<void> checkForUpdates() async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    notifyListeners();
    try {
      final update = await UpdateChecker.check();
      _availableUpdate = update;
    } on Object {
      _availableUpdate = null;
    } finally {
      _checkingUpdate = false;
      notifyListeners();
    }
  }

  /// 导入存档文本，成功返回 null，失败返回错误信息。
  String? importSave(String text, {String source = '手动粘贴'}) {
    final database = _songDatabase;
    if (database == null) return '曲库尚未加载完成';
    try {
      final parsed = LocalSaveParser.parse(text);
      if (parsed.scores.isEmpty) {
        return '存档中没有解析到任何成绩，请确认内容是否完整';
      }
      _scores = parsed.scores;
      _rks = calculateRks(_scores, database);
      _saveSourceLabel = source;
      _rawText = text;
      _otherEntries = parsed.otherEntries;
      unawaited(
        SaveCache.save(
          scores: _scores,
          rawText: text,
          source: source,
          otherEntries: parsed.otherEntries,
        ),
      );
      notifyListeners();
      return null;
    } on FormatException catch (error) {
      return error.message;
    } on Object catch (error) {
      return '解析失败：$error';
    }
  }

  /// 导入云存档解析出的成绩（无本地 XML 原文）。
  void importCloudScores(List<Score> scores, {String? nickname}) {
    final database = _songDatabase;
    if (database == null) {
      throw StateError('曲库尚未加载完成');
    }
    _scores = List.unmodifiable(scores);
    _rks = calculateRks(_scores, database);
    _saveSourceLabel =
        '云存档${nickname != null && nickname.isNotEmpty ? '（$nickname）' : ''}';
    _rawText = null;
    _otherEntries = const {};
    unawaited(SaveCache.save(scores: _scores, source: _saveSourceLabel));
    notifyListeners();
  }

  /// 导出为 Phigros 本地存档 XML（加密）。
  String exportXml() {
    if (_scores.isEmpty) {
      throw StateError('当前没有可导出的存档');
    }
    return LocalSaveExporter.exportXml(
      scores: _scores,
      otherEntries: _otherEntries,
    );
  }

  /// 读取本地备份列表。
  Future<void> loadBackups() async {
    try {
      _backups = await BackupStore.list();
    } on Object {
      _backups = const [];
    }
    notifyListeners();
  }

  /// 为当前存档创建备份，成功返回 null。
  Future<String?> createBackup({String? label}) async {
    final raw = _rawText;
    if (raw == null || _scores.isEmpty) {
      return '当前没有可备份的存档';
    }
    try {
      final backup = await BackupStore.create(
        rawText: raw,
        scoreCount: _scores.length,
        source: _saveSourceLabel,
        label: label,
      );
      _backups = [..._backups, backup]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      notifyListeners();
      return null;
    } on Object catch (error) {
      return '创建备份失败：$error';
    }
  }

  /// 从备份恢复，成功返回 null。
  String? restoreBackup(SaveBackup backup) {
    return importSave(backup.rawText, source: '备份 ${backup.label}');
  }

  /// 删除备份。
  Future<void> deleteBackup(String id) async {
    await BackupStore.delete(id);
    await loadBackups();
  }

  /// 备份目录路径（用于展示）。
  Future<String> backupDirectory() => BackupStore.directoryPath();

  void clearSave() {
    _scores = const [];
    _rks = null;
    _saveSourceLabel = null;
    _rawText = null;
    _otherEntries = const {};
    unawaited(SaveCache.clear());
    notifyListeners();
  }
}
