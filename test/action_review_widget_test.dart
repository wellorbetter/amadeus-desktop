import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/action_review/action_review.dart';
import 'package:timepet/services/shared_step.dart';

void main() {
  testWidgets('cancel confirmation without running an action', (t) async {
    bool? result;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async {
              result = await confirmAction(
                c,
                const SharedStep('open', 'example', true),
                SharedAction.complete,
              );
            },
            child: const Text('Review'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Review'));
    await t.pumpAndSettle();
    await t.tap(find.text('取消'));
    await t.pumpAndSettle();
    expect(result, isFalse);
  });
}
