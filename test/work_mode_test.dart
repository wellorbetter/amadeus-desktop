import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:timepet/work_mode/work_mode.dart';
import 'package:timepet/people_recall/people_recall.dart';
import 'package:timepet/attention/attention.dart';
import 'package:timepet/attention_feedback/attention_feedback.dart';

void main() {
  test('单条回顾可追问原文，多条或过期不猜，按最新授权与归类重读', () {
    final root = Directory.systemTemp.createTempSync('mock-recall');
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File('${root.path}/mock.sqlite');
    final db = sqlite3.open(file.path);
    addTearDown(db.close);
    db.execute("""
      CREATE TABLE settings(enabled,profile,goals);
      INSERT INTO settings VALUES(1,'','');
      CREATE TABLE recall_people(id,name,alias,relation,note);
      INSERT INTO recall_people VALUES(1,'示例角色','','搭档','');
      CREATE TABLE events(id,person,at,summary,raw,historical,task,done,work);
      CREATE VIEW recall_scoped AS SELECT * FROM events;
      INSERT INTO events VALUES(1,1,1,'生活摘要','生活原始资料',0,1,0,0),
        (2,1,2,'工作摘要','工作原始资料',0,1,0,1);
    """);
    final query = PeopleRecall(file);
    final now = DateTime(2030, 6, 1);
    final review = query.answer('工作小结', now: now);
    expect(review, contains('示例角色'));
    expect(review, isNot(contains('工作原始资料')));
    expect(query.answer('看原文', now: now), contains('工作原始资料'));
    expect(query.answer('看原文 1', now: now), isNot(contains('生活原始资料')));
    query.answer('回忆 示例角色', now: now);
    expect(query.answer('看来源', now: now), contains('生活原始资料'));
    query.answer('工作小结', now: now);
    expect(
      query.answer('看原文', now: now.add(const Duration(minutes: 5))),
      contains('事件编号'),
    );
    db.execute("INSERT INTO events VALUES(3,1,3,'另一个事项','另一份资料',0,1,0,1)");
    query.answer('工作小结', now: now);
    expect(query.answer('看原文', now: now), contains('事件编号'));
    expect(query.answer('看原文 2', now: now), contains('工作原始资料'));
    expect(PeopleRecall(file).answer('看原文 2'), isNot(contains('工作原始资料')));
    expect(PeopleRecall(file).answer('看工作原文 2'), contains('工作原始资料'));
    db.execute("UPDATE events SET work=0 WHERE id=2");
    expect(query.answer('看工作原文 2'), isNot(contains('工作原始资料')));
    db.execute("DELETE FROM events WHERE id=3");
    expect(query.answer('看工作原文 3'), isNot(contains('另一份资料')));
    db.execute("UPDATE settings SET enabled=0");
    expect(query.answer('看生活原文 1'), contains('授权'));
  });

  test('主动工作提示默认关闭，日间授权可提示，关闭后抛弃在途回复', () {
    final root = Directory.systemTemp.createTempSync('mode-fixture');
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File('${root.path}/mock.sqlite');
    final mode = WorkMode(file);
    final now = DateTime(2030, 1, 5, 10);
    final flag = File('${root.path}/work-mode.enabled');
    expect(mode.reminder(now), isNull);
    final db = sqlite3.open(file.path);
    addTearDown(db.close);
    db.execute("""
      CREATE TABLE settings(enabled,profile,goals);
      INSERT INTO settings VALUES(1,'','');
      CREATE TABLE recall_people(id,name,alias,relation,note);
      INSERT INTO recall_people VALUES(1,'虚构角色','','搭档','');
      CREATE TABLE synthetic(id,person,at,summary,raw,historical,task,done,work);
      INSERT INTO synthetic VALUES(1,1,1,'模拟生活','',0,1,0,0),(2,1,2,'校对样例','',0,1,0,1),
        (3,1,3,'已替代项','',1,1,0,1),(4,1,4,'已完成项','',0,1,1,1);
      CREATE VIEW recall_scoped AS SELECT * FROM synthetic;
    """);
    final query = PeopleRecall(file);
    expect(query.answer('工作小结', now: now), contains('校对样例'));
    expect(query.answer('回忆 虚构角色', now: now), contains('模拟生活'));
    expect(query.answer('回忆 虚构角色', now: now), isNot(contains('校对样例')));
    expect(query.answer('回忆 工作 虚构角色', now: now), contains('校对样例'));
    expect(query.answer('那我的待办', now: now), isNot(contains('模拟生活')));
    expect(mode.reminder(now), isNull);
    flag.createSync();
    expect(mode.reminder(now), contains('校对样例'));
    expect(mode.reminder(DateTime(2030, 1, 5, 1)), isNull);
    final policy = AttentionPolicy(File('${root.path}/policy.json'));
    expect(policy.allows(AttentionReason.work, now), isTrue);
    policy.record(AttentionReason.work, now);
    expect(policy.allows(AttentionReason.work, now), isFalse);
    db.execute('UPDATE settings SET enabled=0');
    expect(mode.reminder(now), isNull);
    db.execute('UPDATE settings SET enabled=1');
    db.execute('UPDATE synthetic SET done=1 WHERE id=2');
    expect(mode.reminder(now), isNull);
    flag.deleteSync();
    expect(mode.mayDeliver(startedWithWork: true), isFalse);
    expect(mode.mayDeliver(startedWithWork: false), isTrue);
  });
}
