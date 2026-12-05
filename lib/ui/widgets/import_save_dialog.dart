import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';

/// 弹出「导入存档」对话框。返回是否成功导入。
Future<bool> showImportSaveDialog(BuildContext context, AppState state) async {
  final controller = TextEditingController();
  String? error;
  var busy = false;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('导入存档'),
            content: SizedBox(
              width: 560,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '将游戏导出的存档粘贴到下方。支持：\n'
                    '· com.PigeonGames.Phigros.v2.playerprefs.xml 文件内容\n'
                    '· 游戏内「导出存档」得到的字符串\n\n'
                    '数据仅在本机解析，不会上传。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    minLines: 6,
                    maxLines: 10,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: '在此粘贴存档内容…',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final data =
                              await Clipboard.getData(Clipboard.kTextPlain);
                          if (data?.text != null) {
                            controller.text = data!.text!;
                          }
                        },
                        icon: const Icon(Icons.content_paste, size: 16),
                        label: const Text('从剪贴板粘贴'),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('取消'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () {
                                setState(() {
                                  busy = true;
                                  error = state.importSave(controller.text);
                                });
                                if (error == null) {
                                  Navigator.of(context).pop(true);
                                } else {
                                  setState(() => busy = false);
                                }
                              },
                        child: Text(busy ? '解析中…' : '解析并导入'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  controller.dispose();
  return result ?? false;
}
