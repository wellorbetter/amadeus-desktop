import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/ui/input_bar.dart';
import 'package:timepet/voice/voice.dart';

class FakeSpeech implements LocalSpeech {
  final result = Completer<String?>();
  bool cancelled = false;
  String? spoken;
  @override
  Future<String?> run({String? readAloud}) {
    spoken = readAloud;
    return result.future;
  }

  @override
  void stop() {
    cancelled = true;
  }
}

void main() {
  late List<FakeSpeech> runs;
  late List<String> messages;
  Future<void> show(WidgetTester t) async {
    runs = [];
    messages = [];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PetInputBar(
            onSend: (text) async {
              messages.add(text);
            },
            spokenText: '示例回答',
            speechFactory: () {
              final speech = FakeSpeech();
              runs.add(speech);
              return speech;
            },
          ),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester t, String tooltip) async {
    await t.tap(find.byTooltip(tooltip));
    await t.pump();
  }

  testWidgets('dictation appends editable draft and waits for send', (t) async {
    await show(t);
    expect(runs, isEmpty);
    await t.enterText(find.byType(TextField), '已有');
    await tap(t, '本机听写');
    runs.single.result.complete('文字');
    await t.pump();
    expect(find.text('已有文字'), findsOneWidget);
    expect(messages, isEmpty);
    await t.enterText(find.byType(TextField), '修订');
    await tap(t, '发送');
    expect(messages, ['修订']);
  });
  testWidgets('cancel discards recognition and stops spoken bubble', (t) async {
    await show(t);
    await tap(t, '本机听写');
    await tap(t, '停止听写');
    expect(runs.first.cancelled, isTrue);
    runs.first.result.complete('已取消');
    await t.pump();
    expect(find.text('已取消'), findsNothing);
    await tap(t, '朗读气泡');
    expect(runs.last.spoken, '示例回答');
    await tap(t, '停止朗读');
    expect(runs.last.cancelled, isTrue);
    expect(messages, isEmpty);
  });
  testWidgets('speech unavailable leaves keyboard input usable', (t) async {
    await show(t);
    await tap(t, '本机听写');
    runs.single.result.complete(null);
    await t.pump();
    expect(find.textContaining('本机语音不可用'), findsOneWidget);
    await t.enterText(find.byType(TextField), '文字');
    await tap(t, '发送');
    expect(messages, ['文字']);
  });
}
