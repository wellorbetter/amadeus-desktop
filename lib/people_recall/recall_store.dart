import 'dart:io';
import 'package:sqlite3/sqlite3.dart';

class RecallStore {
  RecallStore(this.db);
  final Database db;

  static T? authorized<T>(File? file, T Function(RecallStore, Row) use) {
    if (file == null || !file.existsSync()) return null;
    try {
      final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
      try {
        final me = db
            .select('SELECT profile,goals FROM settings WHERE enabled=1')
            .firstOrNull;
        return me == null ? null : use(RecallStore(db), me);
      } finally {
        db.close();
      }
    } on SqliteException {
      return null;
    }
  }

  List<Row> matches(String text, String? id) {
    return id != null
        ? db.select('SELECT * FROM recall_people WHERE id=?', [id])
        : db.select(
            """SELECT * FROM recall_people WHERE instr(?,name)>0
             OR (alias<>'' AND instr(?,alias)>0)
             OR (relation<>'' AND instr(?,relation)>0) ORDER BY id LIMIT 10""",
            [text, text, text],
          );
  }

  Row? byId(int? id) => id == null
      ? null
      : db.select('SELECT * FROM recall_people WHERE id=?', [id]).firstOrNull;

  Row? original(int event, {required bool work}) => db
      .select(
        """SELECT e.id,e.person,e.at,e.raw,e.historical,p.name FROM recall_scoped e
    JOIN recall_people p ON p.id=e.person WHERE e.id=? AND e.work=?""",
        [event, work],
      )
      .firstOrNull;

  Row? pendingWork() => db.select(
    """SELECT e.id,e.summary,p.name FROM recall_scoped e JOIN recall_people p ON p.id=e.person WHERE work=1 AND
    historical=0 AND task=1 AND done=0 ORDER BY at DESC,e.id DESC LIMIT 1""",
  ).firstOrNull;

  List<Row> workReview(DateTime at) {
    final day = at.toLocal();
    final since = DateTime(day.year, day.month, day.day - 6);
    return db.select(
      """SELECT e.id,at,summary,historical,task,done,p.name FROM recall_scoped e JOIN recall_people p ON p.id=e.person WHERE work=1
      AND historical=0 AND ((at>=? AND at<=?) OR (task=1 AND done=0))
      ORDER BY (task=1 AND done=0) DESC,at DESC,e.id DESC LIMIT 12""",
      [since.millisecondsSinceEpoch, at.millisecondsSinceEpoch],
    );
  }

  List<Row> events(
    int person,
    String keyword, {
    required bool tasks,
    required bool history,
    required bool work,
  }) {
    final scoped = db
        .select(
          "SELECT 1 FROM sqlite_master WHERE type='view' AND name='recall_scoped'",
        )
        .isNotEmpty;
    if (!scoped && work) return [];
    return db.select(
      """SELECT id,at,summary,historical,task,done
          FROM ${scoped ? 'recall_scoped' : 'recall_events'} WHERE person=? ${scoped ? 'AND work=?' : ''} AND (instr(summary,?) OR instr(raw,?))
          ${tasks
          ? 'AND task=1 AND done=0 AND historical=0'
          : history
          ? ''
          : 'AND historical=0'}
          ORDER BY at DESC,id DESC LIMIT 5""",
      [person, if (scoped) work, keyword, keyword],
    );
  }
}

String renderEvents(List<Row> rows, {bool showPerson = false}) {
  final lines = rows.map((e) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      e['at'],
    ).toString().split(' ').first;
    final status = e['historical'] == 1
        ? '已替代'
        : e['task'] == 0
        ? '记录'
        : e['done'] == 1
        ? '已完成'
        : '待完成';
    final who = showPerson ? '${e["name"]} · ' : '';
    return '$who$date 记录 · $status · ${e["summary"]}〔事件 ${e["id"]}〕';
  });

  return lines.join('\n');
}
