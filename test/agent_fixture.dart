import 'dart:io';
import 'package:sqlite3/sqlite3.dart';

Database fixture(File file, DateTime now) {
  final db = sqlite3.open(file.path);
  final stamp = now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
  db.execute("""
  CREATE TABLE settings(enabled,profile,goals);
  INSERT INTO settings VALUES(1,'模拟画像','模拟目标');
  CREATE TABLE agent_permissions(id,local_planning,personal_nudges);
  INSERT INTO agent_permissions VALUES(1,0,0);
  CREATE TABLE recall_people(id,name,alias,relation,note);
  INSERT INTO recall_people VALUES(1,'小蓝','蓝一','同学','虚构资料'),(2,'示例乙','','队友','');
  CREATE TABLE events(id,person,at,summary,raw,historical,task,done,work,owner,due);
  INSERT INTO events VALUES
    (1,1,1,'周五看展','周五场',1,1,0,0,'self',null),
    (2,1,$stamp,'周日看展带两张票','改到周日，记得带两张票。',0,1,0,0,'self',null),
    (3,2,$stamp,'中午交样','合成工作原话',0,1,0,1,'self',$stamp+7200000),
    (4,2,$stamp+1,'下月整理相册','合成工作事项',0,1,0,1,'self',$stamp+2678400000),
    (5,2,$stamp,'对方还书','对方归还',0,0,0,0,'other',null);
  CREATE VIEW recall_scoped AS SELECT * FROM events WHERE (SELECT enabled FROM settings)=1;
  CREATE VIEW recall_agenda AS SELECT e.*,p.name FROM recall_scoped e JOIN recall_people p ON p.id=e.person;
  """);
  return db;
}
