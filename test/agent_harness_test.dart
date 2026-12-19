import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timepet/agent_harness/agent_harness.dart';
import 'package:timepet/agent_harness/recall_plan.dart';
import 'package:timepet/people_recall/people_recall.dart';
import 'agent_fixture.dart';

void main() {
  final now = DateTime(2030, 1, 10, 10);
  late Database db;
  late File file;
  setUp(() {
    final root = Directory.systemTemp.createTempSync('demo');
    addTearDown(() => root.deleteSync(recursive: true));
    file = File('${root.path}/demo.db');
    db = fixture(file, now);
    addTearDown(db.close);
  });
  test('零散线索不要求先提供姓名，追问保留依据，转到闲聊即结束', () {
    for (final input in [
      '我答应过谁带票？',
      '周末看展要带什么？',
      '我有没有漏掉什么事',
      '回忆 关键词 看展',
      '我上次跟小蓝说的那个展改到哪天了？',
    ]) {
      final agent = PeopleRecall(file);
      final result = agent.answer(input, now: now);
      expect(result, contains('周日看展带两张票'), reason: input);
      expect(result, isNot(contains('周五看展')));
      expect(result, isNot(contains('交样')));
      expect(agent.answer('看来源', now: now), contains('改到周日'));
      expect(agent.answer('今天天气怎样', now: now), isNull);
      expect(agent.answer('看原文', now: now), contains('事件编号'));
    }
    expect(
      PeopleRecall(file).answer('帮我总结一下这周的工作', now: now),
      contains('中午交样'),
    );
  });
  test('工具清单拒绝写入、扩大范围和捏造关键词', () {
    for (final value in [
      {'tool': 'delete', 'keyword': ''},
      {'tool': 'search', 'keyword': '票', 'work': true},
      {'tool': 'search', 'keyword': '不存在'},
      42,
    ]) {
      expect(RecallPlan.parse(value, '票'), isNull);
    }
  });
  test('本机规划只收到这一问，按工具查询，错误、扩大范围和撤权受限', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final agent = AgentHarness(
      PeopleRecall(file),
      planner: LocalPlanner(
        port: server.port,
        readAsset: (path) => File(path).readAsString(),
      ),
    );
    final responses = [
      '{"tool":"search","keyword":"票"}',
      '{"tool":"search","keyword":"交样","work":true}',
      '?',
      '{"tool":"commitments","keyword":""}',
    ];
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      expect(body, isNot(contains('合成工作原话')));
      expect(body, isNot(contains('模拟目标')));
      final messages = jsonDecode(body)['messages'];
      expect(messages[0]['content'], contains('规划器'));
      expect(messages[0]['content'], contains('工作范围'));
      expect(messages, hasLength(2));
      if (responses.length == 1) db.execute('UPDATE settings SET enabled=0');
      request.response.write(
        jsonEncode({
          'message': {'content': responses.removeAt(0)},
        }),
      );
      await request.response.close();
    });
    expect(await agent.answer('票在哪儿'), isNull);
    db.execute('UPDATE agent_permissions SET local_planning=1');
    expect(await agent.answer('票在哪儿'), contains('小蓝'));
    expect(await agent.answer('回忆 关键词 交样'), isNot(contains('中午交样')));
    expect(await agent.answer('最近我还有什么承诺？'), contains('周日看展'));
    expect(await agent.answer('帮我查查'), contains('授权'));
    expect(responses, isEmpty);
  });
}
