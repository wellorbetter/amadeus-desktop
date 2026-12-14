import 'dart:io';
import 'recall_store.dart';
import '../agent_harness/recall_plan.dart';

/// Keep references only. Each turn reopens authorized views and checks scope.
class PeopleRecall {
  PeopleRecall(this.file);
  factory PeopleRecall.local() {
    final root = Platform.environment['LOCALAPPDATA'];
    return PeopleRecall(
      root == null ? null : File('$root/TimeTrace/people.sqlite'),
    );
  }
  final File? file;
  int? _person, _singleEvent;
  bool _work = false;
  DateTime? _last;
  static const _hint = '\n本机回忆 · 输入“退出回忆”返回聊天';

  void clear() {
    _last = null;
    _person = null;
    _singleEvent = null;
    _work = false;
  }

  String? answer(String input, {DateTime? now, RecallPlan? planned}) {
    final text = input.trim(), time = now ?? DateTime.now();
    if (text == '退出回忆') {
      clear();
      return '已退出本机回忆。';
    }
    final following = RegExp(
      r'^(那|然后|他|她|还要|还需|还有|关系|改期|历史|后来|待办|承诺|#\d+|看(?:工作|生活)?(?:原文|来源))',
    ).hasMatch(text);
    final contextActive =
        _last != null && time.difference(_last!) < const Duration(minutes: 5);
    if (!contextActive) clear();
    final offline = RecallPlan.offline(text);
    final plan = (planned?.tool == MemoryTool.chat ? null : planned) ?? offline;
    if (plan == null && !(following && contextActive)) {
      clear();
      return null;
    }
    final previous = _singleEvent;
    _singleEvent = null;
    if (!following) {
      _work = false;
      _person = null;
    }
    if (text.contains('工作')) _work = true;
    if (text.contains('生活') || RegExp('不含工作|不要工作|排除工作').hasMatch(text)) {
      _work = false;
    }
    _last = time;
    final response = RecallStore.authorized(file, (store, me) {
      final request = RegExp(
        r'^看(?:工作|生活)?(?:原文|来源)(?:\s*#?(\d+))?$',
      ).firstMatch(text);
      if (request != null) {
        final number = request[1];
        final id = number == null ? previous : int.tryParse(number);
        if (id == null) return '请先查到一条记录，或在“看原文”后加上事件编号。$_hint';
        final source = store.original(id, work: _work);
        if (source == null) return '当前范围内没有这条记录。$_hint';
        _person = source['person'];
        _singleEvent = id;
        final date = DateTime.fromMillisecondsSinceEpoch(
          source['at'],
        ).toString().split(' ').first;
        final state = source['historical'] == 1 ? '已替代的原文' : '原文';
        return '${source["name"]} · $date · $state〔事件 $id〕\n${source["raw"]}$_hint';
      }
      if (text.contains('我的目标') || text.contains('我的画像')) {
        return '已确认的自我画像 · ${me["profile"]}\n当前目标 · ${me["goals"]}$_hint';
      }
      if (plan?.tool == MemoryTool.clarify) return '还记得人物、日期或一个关键词吗？$_hint';
      final tool = plan?.tool ?? MemoryTool.search;
      final keyword =
          RegExp(r'关键词\s*(.+)$').firstMatch(text)?.group(1)?.trim() ??
          plan?.keyword ??
          '';
      if (tool == MemoryTool.review) {
        final day = time.toLocal();
        final week = RegExp('本周|这周').hasMatch(text);
        final today = RegExp('今天|今日|每日').hasMatch(text);
        final start = DateTime(
          day.year,
          day.month,
          day.day - (week ? day.weekday - 1 : 0),
        );
        final rows = _work && !week && !today
            ? store.workReview(time)
            : store.across(
                work: _work,
                tasks: false,
                history: false,
                keyword: keyword,
                since: today || week
                    ? start
                    : DateTime(day.year, day.month, day.day - 6),
                until: time,
              );
        if (rows.isEmpty) return '没有匹配的${_work ? "工作" : "生活"}记录。$_hint';
        if (rows.length == 1) _singleEvent = rows.single['id'];
        final period = week
            ? '本周'
            : today
            ? '今天'
            : _work
            ? '近七天与未完成承诺'
            : '近七天';
        return '${_work ? "工作" : "生活"}小结 · $period（最多 12 条）\n${renderEvents(rows, showPerson: true)}$_sourceHint$_hint';
      }
      final id = RegExp(r'#(\d+)').firstMatch(text)?.group(1);
      final matches = store.matches(text, id);
      if (matches.length > 1) {
        _person = null;
        final choices = matches
            .map((p) => '#${p["id"]} ${p["name"]} · ${p["relation"]}')
            .join('\n');
        return '请用编号指定人物，例如 #${matches.first["id"]} 待办\n$choices$_hint';
      }
      final p =
          matches.firstOrNull ??
          (id == null && following ? store.byId(_person) : null);
      _person = p?['id'];
      final who = p == null
          ? ''
          : '${p["name"]} #${p["id"]} · ${p["relation"]}';
      const missing = '请给出人物簿中的称呼、别名或编号。$_hint';
      if (RegExp('关系|看法|人物资料').hasMatch(text)) {
        return p == null ? missing : '$who\n我的备注 · ${p["note"]}$_hint';
      }
      if (p == null && (id != null || RegExp('^(那|他|她|然后)').hasMatch(text))) {
        return missing;
      }
      final tasks = tool == MemoryTool.commitments;
      final history = tool == MemoryTool.history;
      final term = keyword.isNotEmpty
          ? keyword
          : p == null
          ? clue(text)
          : '';
      if (p == null && term.isEmpty && !tasks) return missing;
      final rows = store.across(
        work: _work,
        tasks: tasks,
        history: history,
        keyword: term,
        person: _person,
      );
      if (rows.isEmpty) {
        return p == null ? '没有匹配的已确认记录。$missing' : '$who\n没有匹配的已确认记录。$_hint';
      }
      if (rows.length == 1) {
        _singleEvent = rows.single['id'];
        _person = rows.single['person'];
      }
      return '${p == null ? "按线索找到的记录" : who}\n${renderEvents(rows, showPerson: p == null)}$_sourceHint$_hint';
    });
    if (response != null) return response;
    clear();
    return '人物簿不可用。请在 TimeTrace 记忆历史中打开人物簿并检查本机查询授权。$_hint';
  }

  String get _sourceHint =>
      _singleEvent == null ? '\n输入“看来源”加事件编号核对' : '\n输入“看来源”核对';
}
