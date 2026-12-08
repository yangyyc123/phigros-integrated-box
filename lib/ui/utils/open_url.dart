import 'dart:io' show Process, Platform;

import 'package:url_launcher/url_launcher.dart';

/// 用系统浏览器打开外部链接。
///
/// Windows 优先走系统 Shell（不依赖插件），其余平台用 url_launcher。
Future<bool> openExternalUrl(String url) async {
  if (Platform.isWindows) {
    try {
      await Process.start(
        'cmd',
        <String>['/c', 'start', '', url],
        runInShell: true,
      );
      return true;
    } on Object {
      // 失败后回退到 url_launcher。
    }
  }

  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return true;
    }
    return await launchUrl(uri);
  } on Object {
    return false;
  }
}
