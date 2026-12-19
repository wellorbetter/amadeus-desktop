import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/ui/model_recovery.dart';

void main() {
  for (final missing in [false, true]) {
    testWidgets('standalone controls, missing = $missing', (tester) async {
      final used = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModelRecovery(
              missing: missing,
              chat: () => used.add('chat'),
              choose: () => used.add('choose'),
              settings: () => used.add('settings'),
            ),
          ),
        ),
      );
      expect(find.textContaining(missing ? '原形象不可用' : '暂未选择'), findsOneWidget);
      await tester.tap(find.text('对话'));
      await tester.tap(find.byTooltip('设置'));
      await tester.tap(find.text('选择模型'));
      expect(used, ['chat', 'settings', 'choose']);
    });
  }
}
