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

  Row? nextAction(DateTime now, {required bool work, required bool personal}) {
    if (!hasAgenda) {
      return work
          ? db.select(
              """SELECT e.id,e.summary,p.name,e.work,NULL AS due FROM recall_scoped e
        JOIN recall_people p ON p.id=e.person WHERE work=1 AND historical=0 AND task=1 AND done=0 ORDER BY at DESC,e.id DESC LIMIT 1""",
            ).firstOrNull
          : null;
    }
    final tomorrow = DateTime(now.year, now.month, now.day + 2);
    return db
        .select(
          """SELECT id,name,summary,work,due FROM recall_agenda
      WHERE historical=0 AND owner='self' AND task=1 AND done=0
      AND (due IS NULL OR due<?)
      AND ((work=1 AND ?) OR (work=0 AND ? AND (SELECT personal_nudges FROM agent_permissions WHERE id=1)=1))
      ORDER BY due IS NULL,due,at DESC,id DESC LIMIT 1""",
          [tomorrow.millisecondsSinceEpoch, work, personal],
        )
        .firstOrNull;
  }

  bool get hasAgenda => db
      .select(
        "SELECT 1 FROM sqlite_master WHERE type='view' AND name='recall_agenda'",
      )
      .isNotEmpty;

  List<Row> workReview(DateTime at) {
    final day = at.toLocal();
    final since = DateTime(day.year, day.month, day.day - 6);
    if (hasAgenda) {
      return db.select(
        """SELECT id,at,summary,historical,task,done,name,due,owner FROM recall_agenda WHERE work=1 AND historical=0
      AND ((at>=? AND at<=?) OR (task=1 AND done=0))
      ORDER BY (task=1 AND done=0) DESC,due IS NULL,due,at DESC,id DESC LIMIT 12""",
        [since.millisecondsSinceEpoch, at.millisecondsSinceEpoch],
      );
    }
    return db.select(
      """SELECT e.id,at,summary,historical,task,done,p.name FROM recall_scoped e JOIN recall_people p ON p.id=e.person WHERE work=1
      AND historical=0 AND ((at>=? AND at<=?) OR (task=1 AND done=0))
      ORDER BY (task=1 AND done=0) DESC,at DESC,e.id DESC LIMIT 12""",
      [since.millisecondsSinceEpoch, at.millisecondsSinceEpoch],
    );
  }

  bool get localPlanning =>
      db
          .select('SELECT local_planning FROM agent_permissions WHERE id=1')
          .firstOrNull?['local_planning'] ==
      1;

  List<Row> across({
    required bool work,
    required bool tasks,
    required bool history,
    required String keyword,
    DateTime? since,
    DateTime? until,
    int? person,
  }) {
    final scoped = db
        .select(
          "SELECT 1 FROM sqlite_master WHERE type='view' AND name='recall_scoped'",
        )
        .isNotEmpty;
    if (!scoped && work) return [];
    final agenda = hasAgenda;
    final view = agenda
        ? 'recall_agenda'
        : scoped
        ? 'recall_scoped'
        : 'recall_events';
    // For short fragments such as 带票 also find 带两张票, never treat user input as a pattern.
    final loose = RegExp(r'^[一-龥]{2,5}$').hasMatch(keyword);
    final pattern = loose ? '%${keyword.split("").join("%")}%' : '';
    return db.select(
      """
      SELECT e.id,e.person,e.at,e.summary,e.historical,e.task,e.done,p.name,
        ${agenda ? 'e.due,e.owner' : 'NULL AS due,NULL AS owner'}
      FROM $view e JOIN recall_people p ON p.id=e.person
      WHERE ${scoped ? 'e.work=? AND ' : ''} ${person != null ? 'e.person=? AND ' : ''}
        (instr(e.summary,?) OR instr(e.raw,?) ${loose ? 'OR e.summary LIKE ? OR e.raw LIKE ?' : ''})
      ${tasks ? 'AND e.task=1 AND e.done=0' : ''}
      ${history ? '' : 'AND e.historical=0'}
      ${since != null ? 'AND e.at>=? AND e.at<=?' : ''}
      ORDER BY due IS NULL,due,e.at DESC,e.id DESC LIMIT ?
    """,
      [
        if (scoped) work,
        ?person,
        keyword,
        keyword,
        if (loose) ...[pattern, pattern],
        if (since != null) ...[
          since.millisecondsSinceEpoch,
          until!.millisecondsSinceEpoch,
        ],
        person == null ? 12 : 5,
      ],
    );
  }
}

String renderEvents(List<Row> rows, {bool showPerson = false}) {
  final lines = rows.map((e) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      e['at'],
    ).toString().split(' ').first;
    final owner = e.keys.contains('owner') ? e['owner'] : null;
    final status = e['historical'] == 1
        ? '已替代'
        : owner == 'other'
        ? '等待对方'
        : owner == 'cancelled'
        ? '已取消'
        : e['task'] == 0
        ? '记录'
        : e['done'] == 1
        ? '已完成'
        : '待完成';
    final who = showPerson ? '${e["name"]} · ' : '';
    final due = e.keys.contains('due') ? e['due'] : null;
    final dueText = due == null
        ? ''
        : ' · 约定 ${DateTime.fromMillisecondsSinceEpoch(due).toString().substring(0, 16)}';
    return '$who$date 记录$dueText · $status · ${e["summary"]}〔事件 ${e["id"]}〕';
  });

  return lines.join('\n');
}
