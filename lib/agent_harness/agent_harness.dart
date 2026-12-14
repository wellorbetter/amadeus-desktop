import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../people_recall/people_recall.dart';
import '../people_recall/recall_store.dart';
import 'recall_plan.dart';

/// Plans from the current question only. No database rows go to the model.
class LocalPlanner {
  LocalPlanner({this.port = 11434, this.readAsset});
  final int port;
  final Future<String> Function(String)? readAsset;
  Future<RecallPlan?> plan(String input) async {
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    try {
      return await _request(client, input).timeout(const Duration(seconds: 5));
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<RecallPlan?> _request(HttpClient client, String text) async {
    final load = readAsset ?? rootBundle.loadString;
    final system = await Future.wait(
      [
        'memory-recall',
        'daily-review',
        'work-mode',
      ].map((name) => load('assets/prompts/$name.md')),
    );
    final request = await client.postUrl(
      Uri.http('127.0.0.1:$port', '/api/chat'),
    );
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'model': 'qwen3:0.6b',
        'think': false,
        'stream': false,
        'options': {'temperature': 0, 'num_predict': 100},
        'messages': [
          {'role': 'system', 'content': system.join('\n')},
          {'role': 'user', 'content': text},
        ],
        'format': {
          'type': 'object',
          'properties': {
            'tool': {
              'type': 'string',
              'enum': MemoryTool.values.map((e) => e.name).toList(),
            },
            'keyword': {'type': 'string'},
          },
          'required': ['tool', 'keyword'],
          'additionalProperties': false,
        },
      }),
    );
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final envelope = jsonDecode(await response.transform(utf8.decoder).join());
    if (envelope case {'message': {'content': String reply}}) {
      return RecallPlan.parse(jsonDecode(reply), text);
    }
    return null;
  }
}

class AgentHarness {
  AgentHarness(this.recall, {LocalPlanner? planner})
    : planner = planner ?? LocalPlanner();
  final PeopleRecall recall;
  final LocalPlanner planner;
  bool get enabled =>
      RecallStore.authorized(recall.file, (store, _) => store.localPlanning) ??
      false;

  Future<String?> answer(String input, {DateTime? now}) async {
    final text = input.trim();
    if (text.isEmpty ||
        text.runes.length > 600 ||
        RegExp(r'^(退出回忆|看(?:工作|生活)?(?:来源|原文)|#\d+|我的目标|我的画像)').hasMatch(text) ||
        !enabled) {
      return recall.answer(text, now: now);
    }
    final plan = await planner.plan(text);
    if (!enabled) return '本机查询授权已变更，请重新提问。';
    return recall.answer(text, now: now, planned: plan);
  }
}
