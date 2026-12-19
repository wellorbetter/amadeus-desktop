import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/agent_policy/prompt_book.dart';
import 'package:timepet/agent_policy/agenda.dart';
import 'package:timepet/people_recall/people_recall.dart';
import 'agent_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final at = DateTime(2030, 1, 10, 10);
  test('实际资源装配，生活问候无个人语料，普通对话按类别装配', () async {
    final book = PromptBook();
    Future<String> system(bool allow) => book.compose(
      persona: '模拟助手',
      automatic: true,
      contextual: allow,
      history: '历史片段',
      profile: '示例画像',
      activity: '演示数据',
      memories: [
        {'category': 'goal', 'content': '模拟目标'},
        {'category': 'relationship', 'content': '虚构关系'},
      ],
    );
    final blocked = await system(false);
    expect(blocked, contains('工作范围'));
    expect(blocked, contains('主动消息'));
    for (final clue in ['历史片段', '示例画像', '演示数据', '模拟目标', '虚构关系']) {
      expect(blocked, isNot(contains(clue)));
      expect(await system(true), contains(clue));
    }
    expect(await book.section('daily-review'), contains('review'));
    expect(await book.section('memory-reflect'), contains('JSON'));
  });
  test('临近事项优先，远期、已完成、取消和无授权时静默', () {
    final root = Directory.systemTemp.createTempSync('demo-policy');
    addTearDown(() => root.deleteSync(recursive: true));
    final f = File('${root.path}/mock.db');
    final db = fixture(f, at);
    addTearDown(db.close);
    final agenda = Agenda(f);
    final flag = File('${root.path}/work-mode.enabled');
    String? query() => agenda.next(at, work: true, personal: true)?.message;
    expect(query(), isNull);
    flag.createSync();
    expect(query(), contains('中午交样'));
    expect(
      agenda.next(DateTime(2030, 1, 10, 23), work: true, personal: true),
      isNull,
    );
    expect(agenda.next(at, work: false, personal: true), isNull);
    db.execute('UPDATE events SET done=1 WHERE id=3');
    expect(query(), isNull);
    db.execute('UPDATE agent_permissions SET personal_nudges=1');
    expect(query(), contains('带两张票'));
    flag.deleteSync();
    expect(query(), contains('生活'));
    db.execute("UPDATE events SET owner='cancelled' WHERE id=2");
    expect(query(), isNull);
    db.execute("UPDATE events SET owner='other' WHERE id=2");
    expect(query(), isNull);
    db.execute('UPDATE settings SET enabled=0');
    expect(query(), isNull);
    expect(PeopleRecall(f).answer('工作小结'), contains('授权'));
  });
}
