import 'dart:io';
import 'package:sqlite3/sqlite3.dart';

/// A local conversation never enters the ordinary chat history or model prompt.
class PeopleRecall {
  PeopleRecall(this.file);
  factory PeopleRecall.local() {
    final root = Platform.environment['LOCALAPPDATA'];
    return PeopleRecall(
      root == null ? null : File('$root/TimeTrace/people.sqlite'),
    );
  }
  final File? file;
  int? _person;
  DateTime? _last;
  static const _hint = '\n本机回忆 · 输入“退出回忆”返回聊天';
  static final _intent = RegExp(
    r'^(回忆|查记忆|人物簿|我的目标|我的画像|#\d+)|我答应过|我和.+的约定|我跟.+约了|上次.+(约好|说过|答应)|还有什么承诺',
  );

  String? answer(String input, {DateTime? now}) {
    final text = input.trim();
    final time = now ?? DateTime.now();
    if (text == '退出回忆') {
      _person = null;
      _last = null;
      return '已退出本机回忆。';
    }
    if (_last == null && !_intent.hasMatch(text)) return null;
    if (_last != null &&
        time.difference(_last!) >= const Duration(minutes: 5)) {
      _person = null;
    }
    _last = time;
    final path = file;
    if (path == null || !path.existsSync()) return _unavailable();
    try {
      final db = sqlite3.open(path.path, mode: OpenMode.readOnly);
      try {
        final me = db
            .select('SELECT profile,goals FROM settings WHERE enabled=1')
            .firstOrNull;
        if (me == null) return _unavailable();
        if (text.contains('我的目标') || text.contains('我的画像')) {
          return '已确认的自我画像 · ${me["profile"]}\n当前目标 · ${me["goals"]}$_hint';
        }
        final id = RegExp(r'#(\d+)').firstMatch(text);
        final following = RegExp(
          '^(那|然后|他|她|还要|还需|还有|待办|承诺|关系|改期|历史|后来)',
        ).hasMatch(text);
        final matches = id != null
            ? db.select('SELECT * FROM recall_people WHERE id=?', [id[1]])
            : db.select(
                """SELECT * FROM recall_people WHERE instr(?,name)>0
             OR (alias<>'' AND instr(?,alias)>0)
             OR (relation<>'' AND instr(?,relation)>0) ORDER BY id LIMIT 10""",
                [text, text, text],
              );
        if (matches.length > 1) {
          _person = null;
          final choices = matches
              .map((p) => '#${p["id"]} ${p["name"]} · ${p["relation"]}')
              .join('\n');
          return '请用编号指定人物，例如 #${matches.first["id"]} 待办\n$choices$_hint';
        }
        final p =
            matches.firstOrNull ??
            (id == null && following && _person != null
                ? db.select('SELECT * FROM recall_people WHERE id=?', [
                    _person,
                  ]).firstOrNull
                : null);
        if (p == null) {
          _person = null;
          return '请给出人物簿中的称呼、别名或编号。$_hint';
        }
        _person = p['id'];
        final who = '${p["name"]} #${p["id"]} · ${p["relation"]}';
        if (text.contains('关系') ||
            text.contains('看法') ||
            text.contains('人物资料')) {
          return '$who\n我的备注 · ${p["note"]}$_hint';
        }
        final tasks = RegExp('待办|还要|还需|没完成|承诺|答应').hasMatch(text);
        final history = RegExp('改期|原来|历史|变更').hasMatch(text);
        final keyword =
            RegExp(r'关键词\s*(.+)$').firstMatch(text)?.group(1)?.trim() ?? '';
        final rows = db.select(
          """SELECT id,at,summary,historical,task,done
          FROM recall_events WHERE person=? AND (instr(summary,?) OR instr(raw,?))
          ${tasks
              ? 'AND task=1 AND done=0 AND historical=0'
              : history
              ? ''
              : 'AND historical=0'}
          ORDER BY at DESC,id DESC LIMIT 5""",
          [_person, keyword, keyword],
        );
        if (rows.isEmpty) return '$who\n没有匹配的已确认记录。$_hint';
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
          return '$date 记录 · $status · ${e["summary"]}〔事件 ${e["id"]}〕';
        });
        return '$who\n${lines.join("\n")}$_hint';
      } finally {
        db.close();
      }
    } on SqliteException {
      return _unavailable();
    }
  }

  String _unavailable() {
    _person = null;
    return '人物簿不可用。请在 TimeTrace 记忆历史中打开人物簿并检查本机查询授权。$_hint';
  }
}
