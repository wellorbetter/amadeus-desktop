import 'dart:io';
import 'recall_store.dart';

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
  int? _singleEvent;
  bool _work = false;
  DateTime? _last;
  static const _hint = '\n本机回忆 · 输入“退出回忆”返回聊天';
  static final _intent = RegExp(
    r'^(看(?:工作|生活)?(?:原文|来源)|工作小结|工作总结|总结工作|回忆|查记忆|人物簿|我的目标|我的画像|#\d+)|我答应过|我和.+的约定|我跟.+约了|上次.+(约好|说过|答应)|还有什么承诺',
  );

  String? answer(String input, {DateTime? now}) {
    final text = input.trim();
    final time = now ?? DateTime.now();
    if (text == '退出回忆') {
      _person = null;
      _last = null;
      _singleEvent = null;
      _work = false;
      return '已退出本机回忆。';
    }
    if (_last == null && !_intent.hasMatch(text)) return null;
    final expired =
        _last == null || time.difference(_last!) >= const Duration(minutes: 5);
    if (expired) _person = null;
    final previous = expired ? null : _singleEvent;
    _singleEvent = null;
    if (expired || text.startsWith('回忆') || text.contains('生活')) _work = false;
    if (text.contains('工作')) _work = true;
    _last = time;
    return RecallStore.authorized(file, (store, me) {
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
          if (RegExp('工作小结|工作总结|总结工作').hasMatch(text)) {
            _person = null;
            final rows = store.workReview(time);
            if (rows.length == 1) _singleEvent = rows.single["id"];
            return rows.isEmpty
                ? '没有匹配的工作记录。$_hint'
                : '工作小结 · 近七天与未完成承诺（最多 12 条）\n${renderEvents(rows, showPerson: true)}$_sourceHint$_hint';
          }
          if (text.contains('我的目标') || text.contains('我的画像')) {
            return '已确认的自我画像 · ${me["profile"]}\n当前目标 · ${me["goals"]}$_hint';
          }
          final id = RegExp(r'#(\d+)').firstMatch(text);
          final following = RegExp(
            '^(那|然后|他|她|还要|还需|还有|待办|承诺|关系|改期|历史|后来)',
          ).hasMatch(text);
          final matches = store.matches(text, id?[1]);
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
          final rows = store.events(
            _person!,
            keyword,
            tasks: tasks,
            history: history,
            work: _work,
          );
          if (rows.isEmpty) return '$who\n没有匹配的已确认记录。$_hint';
          if (rows.length == 1) _singleEvent = rows.single["id"];
          return '$who\n${renderEvents(rows)}$_sourceHint$_hint';
        }) ??
        _unavailable();
  }

  String get _sourceHint =>
      _singleEvent == null ? '\n输入“看来源”加事件编号核对' : '\n输入“看来源”核对';

  String _unavailable() {
    _person = null;
    _work = false;
    return '人物簿不可用。请在 TimeTrace 记忆历史中打开人物簿并检查本机查询授权。$_hint';
  }
}
