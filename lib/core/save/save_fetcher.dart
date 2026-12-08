import 'dart:io';

import 'package:flutter/services.dart';

/// 自动获取游戏存档的结果状态。
enum SaveFetchStatus {
  /// 成功读取到存档内容。
  success,

  /// 无法读取（没有 Root / Shizuku 或未授权）。
  unavailable,

  /// 当前平台不支持（桌面端）。
  unsupported,

  /// 读取过程出错。
  error,
}

class SaveFetchResult {
  const SaveFetchResult({
    required this.status,
    this.content,
    this.source,
    this.shizukuState,
    this.path,
    this.message,
  });

  final SaveFetchStatus status;
  final String? content;

  /// `root` 或 `shizuku`。
  final String? source;

  /// `not_running` / `no_permission` / `ready` / `error`。
  final String? shizukuState;

  final String? path;
  final String? message;
}

/// 通过原生通道读取 Phigros 本地存档（Android：Root / Shizuku）。
class SaveFetcher {
  SaveFetcher._();

  static const MethodChannel _channel = MethodChannel('phigros_toolbox/save');

  /// 当前平台是否为 Android（自动获取仅安卓可用）。
  static bool get isAndroid => Platform.isAndroid;

  /// 检测 Root / Shizuku 状态。
  static Future<Map<String, String>> status() async {
    if (!isAndroid) return const {};
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('status');
      return (result ?? const {}).map(
        (key, value) => MapEntry('$key', '$value'),
      );
    } on Object {
      return const {};
    }
  }

  /// 尝试自动读取存档。
  static Future<SaveFetchResult> fetch() async {
    if (!isAndroid) {
      return const SaveFetchResult(
        status: SaveFetchStatus.unsupported,
        message: '自动获取仅在 Android 端可用；桌面端请手动选择存档文件。',
      );
    }
    try {
      final result =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('fetch');
      if (result == null) {
        return const SaveFetchResult(
          status: SaveFetchStatus.error,
          message: '没有返回数据',
        );
      }
      final status = '${result['status'] ?? ''}';
      switch (status) {
        case 'success':
          return SaveFetchResult(
            status: SaveFetchStatus.success,
            content: result['content'] as String?,
            source: result['source'] as String?,
            path: result['path'] as String?,
          );
        case 'unavailable':
          return SaveFetchResult(
            status: SaveFetchStatus.unavailable,
            shizukuState: result['shizuku'] as String?,
            path: result['path'] as String?,
            message: result['message'] as String?,
          );
        default:
          return SaveFetchResult(
            status: SaveFetchStatus.error,
            message: '未知状态：$status',
          );
      }
    } on PlatformException catch (error) {
      return SaveFetchResult(
        status: SaveFetchStatus.error,
        message: '读取失败：${error.message}',
      );
    } on Object catch (error) {
      return SaveFetchResult(
        status: SaveFetchStatus.error,
        message: '读取失败：$error',
      );
    }
  }

  /// 请求 Shizuku 授权（返回是否授权成功）。
  static Future<bool> requestShizukuPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on Object {
      return false;
    }
  }
}
