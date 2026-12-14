import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timepet/people_recall/people_recall.dart';

void main() {
  late Database db;
  late PeopleRecall recall;
  late File file;
  setUp(() {
    final dir = Directory.systemTemp.createTempSync('mock-people');
    addTearDown(() => dir.deleteSync(recursive: true));
    file = File('${dir.path}/fixture.sqlite');
    recall = PeopleRecall(file);
    db = sqlite3.open(file.path);
    addTearDown(() => db.close());
    db.execute("""
      CREATE TABLE settings(enabled, profile, goals);
      INSERT INTO settings VALUES(1,'模拟画像','学习星图');
      CREATE TABLE recall_people(id INTEGER PRIMARY KEY, name, alias, relation, note);
      INSERT INTO recall_people VALUES(1,'小蓝','蓝一','同学','模拟看法'),(2,'小蓝','蓝二','队友','另一同名者');
      CREATE TABLE recall_events(id,person,at,summary,raw,historical,task,done);
      INSERT INTO recall_events VALUES(11,1,20,'周五','原文甲',1,1,0),
        (12,1,22,'周日带票','原文乙',0,1,0),(13,1,24,'订位','原文丙',0,1,1),
        (14,2,28,'其他约定','原文丁',0,0,0);
   """);
  });
  test('普通聊天保持原路，同名先澄清，按编号追问和退出', () {
    expect(recall.answer('聊聊星空'), isNull);
    final list = recall.answer('我和小蓝的约定');
    expect(list, contains('#2'));
    expect(list, isNot(contains('周日')));
    final result = recall.answer('#1');
    expect(result, contains('事件 12'));
    expect(result, isNot(contains('原文')));
    expect(result, isNot(contains('周五')));
    expect(result, isNot(contains('其他约定')));
    final more = recall.answer('那我还要带什么');
    expect(more, contains('周日带票'));
    expect(more, isNot(contains('订位')));
    expect(recall.answer('改期历史'), contains('已替代'));
    expect(recall.answer('退出回忆'), contains('已退出'));
    expect(recall.answer('天气'), isNull);
  });
  test('重建上下文按需读取，新会话不依赖旧摘要', () {
    expect(recall.answer('我的目标'), contains('学习星图'));
    expect(recall.answer('回忆 蓝一 关系'), contains('模拟看法'));
    db.execute("UPDATE settings SET goals='模拟新目标'");
    final fresh = PeopleRecall(file);
    expect(fresh.answer('我的画像'), contains('模拟新目标'));
    final r = fresh.answer('回忆 蓝一 关键词 原文乙');
    expect(r, contains('事件 12'));
    expect(r, isNot(contains('原文乙')));
    expect(fresh.answer('回忆 不存在的人'), contains('称呼'));
    expect(fresh.answer('那我还要带什么'), isNot(contains('周日带票')));
  });
  test('超时清除指代，撤权、无库和异常在本机处理', () {
    final now = DateTime.utc(2030);
    expect(recall.answer('回忆 蓝一', now: now), contains('周日带票'));
    expect(
      recall.answer('那我的待办', now: now.add(const Duration(minutes: 6))),
      contains('称呼'),
    );
    db.execute('UPDATE settings SET enabled=0');
    expect(recall.answer('回忆 蓝一'), contains('授权'));
    expect(recall.answer('那我的待办'), isNot(contains('周日带票')));
    expect(PeopleRecall(null).answer('我的目标'), contains('不可用'));
    db.execute('DROP TABLE settings');
    expect(recall.answer('#1'), contains('不可用'));
  });
}
