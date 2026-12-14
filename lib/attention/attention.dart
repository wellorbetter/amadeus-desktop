enum AttentionReason {
  morning('早间计划', '早上好。有一件授权跟进还没完成，要接着做吗？'),
  personal('生活待办', '生活中有已确认的待办。'),
  work('工作待办', '工作模式下有已确认的待办。'),
  returned('再次回来', '欢迎回来。可以从本机跟进接着做。'),
  switches('应用切换频繁', '刚才切换应用比较频繁。需要回看当前跟进吗？'),
  evening('晚间回顾', '到了晚间，可以在时间流回顾今天，也可以检查未完成的跟进。'),
  pending('长时间未处理', '这条本机跟进已等待一天以上，需要重新安排吗？');

  const AttentionReason(this.label, this.message);
  final String label, message;
}

class Attention {
  String? _lease;
  DateTime? _since;
  int? _switches;
  final _displayed = <AttentionReason, DateTime>{};
  AttentionReason? candidate(
    DateTime now, {
    required String? lease,
    required bool available,
    required bool returned,
    required int? switches,
  }) {
    final previous = _switches;
    _switches = switches;
    if (lease != _lease) {
      _lease = lease;
      _since = now;
    }
    if (lease == null || !available || now.hour < 7 || now.hour >= 23) {
      return null;
    }
    final reasons = [
      if (returned) AttentionReason.returned,
      if (now.hour < 11) AttentionReason.morning,
      if (now.hour >= 20) AttentionReason.evening,
      if (now.difference(_since!) >= const Duration(days: 1))
        AttentionReason.pending,
      if (switches != null && previous != null && switches - previous >= 10)
        AttentionReason.switches,
    ];
    return reasons.where((reason) {
      final last = _displayed[reason];
      return last == null ||
          last.year != now.year ||
          last.month != now.month ||
          last.day != now.day;
    }).firstOrNull;
  }

  void shown(AttentionReason reason, DateTime now) {
    _displayed[reason] = now;
  }
}

bool mayInterrupt({
  required bool enabled,
  required bool asleep,
  required bool focused,
  required bool interacting,
}) => enabled && !asleep && !focused && !interacting;
