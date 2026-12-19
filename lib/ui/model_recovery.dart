import 'package:flutter/material.dart';

class ModelRecovery extends StatelessWidget {
  const ModelRecovery({
    super.key,
    required this.missing,
    required this.chat,
    required this.choose,
    required this.settings,
  });
  final bool missing;
  final VoidCallback chat, choose, settings;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(missing ? '原形象不可用，设置和对话仍保留' : '暂未选择形象，可以直接聊天'),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonal(onPressed: chat, child: const Text('对话')),
              TextButton(onPressed: choose, child: const Text('选择模型')),
              IconButton(
                tooltip: '设置',
                onPressed: settings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
