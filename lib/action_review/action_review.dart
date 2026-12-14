import 'package:flutter/material.dart';
import '../services/shared_step.dart';

enum SharedAction {
  complete('标记完成', '工作台将停止跟进。', 'done'),
  snooze('延后一小时', '一小时内不再提示，不改变原截止时间。', 'waiting');

  const SharedAction(this.label, this.effect, this.expected);
  final String label, effect, expected;
  bool allowed(SharedStep item) =>
      item.status == 'open' &&
      (this == SharedAction.complete ? item.canFinish : item.canSnooze);
}

Future<SharedStep?> runConfirmed(
  SharedStepClient client,
  SharedStep preview,
  SharedAction action,
) async {
  if (!action.allowed(preview)) return null;
  final latest = await client.read();
  if (latest == null ||
      latest.id != preview.id ||
      latest.summary != preview.summary ||
      !action.allowed(latest)) {
    return null;
  }
  final result = await client.read(
    confirmed: action == SharedAction.complete,
    snooze: action == SharedAction.snooze,
  );
  if (result?.status != action.expected) return null;
  final receipt = await client.read();
  return receipt?.status == action.expected && receipt?.id == preview.id
      ? receipt
      : null;
}

Future<bool> confirmAction(
  BuildContext context,
  SharedStep item,
  SharedAction action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(action.label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text(item.summary), Text(action.effect)],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认执行'),
          ),
        ],
      ),
    ) ??
    false;
