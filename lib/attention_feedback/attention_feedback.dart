import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../attention/attention.dart';

enum ReminderChoice {
  helpful('有帮助'),
  later('今天稍后'),
  less('减少频率'),
  mute('关闭此类'),
  reset('恢复默认');

  const ReminderChoice(this.label);
  final String label;
}

class AttentionPolicy {
  AttentionPolicy(this.file) {
    if (!file.existsSync()) return;
    final saved = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    for (final reason in AttentionReason.values) {
      final data = saved[reason.name] as Map?;
      if (data == null) continue;
      if (data['shown'] != null) shown[reason] = DateTime.parse(data['shown']);
      if (data['resume'] != null) {
        resume[reason] = DateTime.parse(data['resume']);
      }
      if (data['rating'] != null) {
        choice[reason] = ReminderChoice.values.byName(data['rating']);
      }
      penalty[reason] = data['less'] ?? 0;
    }
  }
  final File file;
  final shown = <AttentionReason, DateTime>{},
      resume = <AttentionReason, DateTime>{};
  final choice = <AttentionReason, ReminderChoice>{};
  final penalty = <AttentionReason, int>{};
  void save() {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      jsonEncode({
        for (final reason in AttentionReason.values)
          reason.name: {
            'shown': shown[reason]?.toIso8601String(),
            'resume': resume[reason]?.toIso8601String(),
            'rating': choice[reason]?.name,
            'less': penalty[reason] ?? 0,
          },
      }),
      flush: true,
    );
  }

  bool allows(AttentionReason r, DateTime now) {
    final last = shown[r];
    return choice[r] != ReminderChoice.mute &&
        !(resume[r]?.isAfter(now) ?? false) &&
        !DateUtils.isSameDay(last, now) &&
        shown.values.where((d) => DateUtils.isSameDay(d, now)).length < 2;
  }

  void record(AttentionReason r, DateTime now) {
    shown[r] = now;
    save();
  }

  void rate(AttentionReason r, ReminderChoice value, DateTime now) {
    choice[r] = value;
    resume.remove(r);
    switch (value) {
      case ReminderChoice.later:
        resume[r] = now.add(const Duration(hours: 2));
      case ReminderChoice.less:
        final count = ((penalty[r] ?? 0) + 1).clamp(1, 4);
        penalty[r] = count;
        resume[r] = now.add(Duration(days: 1 << count));
      case ReminderChoice.helpful:
      case ReminderChoice.reset:
        penalty.remove(r);
      case ReminderChoice.mute:
        break;
    }
    save();
  }
}

class AttentionSettings extends StatelessWidget {
  const AttentionSettings(this.policy, {super.key});
  final AttentionPolicy policy;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('本机跟进提醒'),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('每天最多两次，同类每天最多一次。减少频率会暂停 2 至 16 天，仍可主动查看。'),
                  for (final r in AttentionReason.values)
                    ListTile(
                      title: Text(r.label),
                      subtitle: Text(
                        [
                          policy.choice[r]?.label ?? '默认',
                          if (policy.resume[r]?.isAfter(DateTime.now()) ??
                              false)
                            '暂停至 ${policy.resume[r].toString().substring(0, 16)}',
                          if (policy.shown[r] != null)
                            '上次展示 ${policy.shown[r].toString().substring(0, 16)}',
                        ].join(' · '),
                      ),
                      onTap: () async {
                        final choice = await showDialog<ReminderChoice>(
                          context: ctx,
                          builder: (d) => SimpleDialog(
                            title: Text(r.label),
                            children: [
                              for (final v in ReminderChoice.values)
                                SimpleDialogOption(
                                  onPressed: () => Navigator.pop(d, v),
                                  child: Text(v.label),
                                ),
                            ],
                          ),
                        );
                        if (choice != null && ctx.mounted) {
                          update(() => policy.rate(r, choice, DateTime.now()));
                        }
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('关闭'),
            ),
          ],
        ),
      ),
    ),
    child: const Text('提醒反馈与设置'),
  );
}
