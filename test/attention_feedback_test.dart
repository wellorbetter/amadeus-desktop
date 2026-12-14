import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/attention/attention.dart';
import 'package:timepet/attention_feedback/attention_feedback.dart';

void main() {
  late Directory temp;
  late File f;
  setUp(() {
    temp = Directory.systemTemp.createTempSync();
    f = File('${temp.path}/test.json');
  });
  tearDown(() => temp.deleteSync(recursive: true));
  final now = DateTime(2026, 5, 5, 10);
  const r = AttentionReason.returned;
  test('per reason cooldown accumulates across restarts and can reset', () {
    final policy = AttentionPolicy(f);
    policy.rate(r, ReminderChoice.less, now);
    policy.rate(r, ReminderChoice.less, now);
    final fresh = AttentionPolicy(f);
    expect(fresh.allows(r, now.add(const Duration(days: 3))), isFalse);
    expect(fresh.allows(r, now.add(const Duration(days: 4))), isTrue);
    fresh.rate(r, ReminderChoice.mute, now);
    expect(fresh.allows(AttentionReason.morning, now), isTrue);
    fresh.rate(r, ReminderChoice.reset, now);
    expect(AttentionPolicy(f).allows(r, now), isTrue);
  });
  test('later, helpful and daily budget use delivered reminders only', () {
    final p = AttentionPolicy(f);
    p.rate(r, ReminderChoice.later, now);
    expect(p.allows(r, now), isFalse);
    p.rate(r, ReminderChoice.helpful, now);
    expect(p.allows(r, now), isTrue);
    p.record(r, now);
    expect(p.allows(r, now), isFalse);
    p.record(AttentionReason.morning, now);
    expect(AttentionPolicy(f).allows(AttentionReason.evening, now), isFalse);
    expect(
      p.allows(AttentionReason.evening, now.add(const Duration(days: 1))),
      isTrue,
    );
    expect(f.readAsStringSync(), isNot(contains(r.message)));
  });
}
