import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/attention/attention.dart';

void main() {
  test('candidate is not a delivery, and no content is required', () {
    final a = Attention();
    AttentionReason? check(
      int day,
      int hour, {
      bool back = false,
      int n = 1,
      String? lease = 'a',
    }) => a.candidate(
      DateTime(2026, 5, day, hour),
      lease: lease,
      available: true,
      returned: back,
      switches: n,
    );
    expect(check(1, 8, lease: null), isNull);
    expect(check(1, 8), AttentionReason.morning);
    expect(check(1, 8), AttentionReason.morning);
    a.shown(AttentionReason.morning, DateTime(2026, 5, 1, 8));
    expect(check(1, 9), isNull);
    expect(check(1, 11, back: true), AttentionReason.returned);
    expect(check(1, 15, n: 20), AttentionReason.switches);
    expect(check(1, 21), AttentionReason.evening);
    expect(check(2, 17), AttentionReason.pending);
    expect(check(2, 17, lease: 'b'), isNull);
    expect(check(2, 23), isNull);
  });
  test('sleep, focus, disabled and interaction suppress interrupts', () {
    for (var i = 0; i < 5; i++) {
      expect(
        mayInterrupt(
          enabled: i != 0,
          asleep: i == 1,
          focused: i == 2,
          interacting: i == 3,
        ),
        i == 4,
      );
    }
    expect(
      Attention().candidate(
        DateTime(2026, 5, 1, 8),
        lease: 'a',
        available: false,
        returned: true,
        switches: 0,
      ),
      isNull,
    );
  });
}
