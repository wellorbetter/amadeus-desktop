enum MemoryTool { search, commitments, history, review, clarify, chat }

class RecallPlan {
  const RecallPlan(this.tool, [this.keyword = '']);
  final MemoryTool tool;
  final String keyword;

  static RecallPlan? parse(Object? value, String input) {
    if (value case {'tool': String name, 'keyword': String keyword}) {
      final tool = MemoryTool.values.where((v) => v.name == name).firstOrNull;
      if (tool != null &&
          (value as Map).length == 2 &&
          keyword.length <= 48 &&
          input.contains(keyword)) {
        return RecallPlan(tool, keyword.trim());
      }
    }
    return null;
  }

  static RecallPlan? offline(String input) {
    if (RegExp(
      '工作小结|总结工作|工作总结|这周的工作|本周工作|今日简报|每日回顾|今天的回顾|生活小结',
    ).hasMatch(input)) {
      return const RecallPlan(MemoryTool.review);
    }
    if (RegExp('改期历史|原来|变更记录|变更历史|^历史').hasMatch(input)) {
      return const RecallPlan(MemoryTool.history);
    }
    if (RegExp(
      '待办|还要|还需|没完成|承诺|答应|要带什么|忘了什么|漏掉|没做|没办|漏了什么|要准备|还有什么事',
    ).hasMatch(input)) {
      return const RecallPlan(MemoryTool.commitments);
    }
    if (RegExp(
      r'^(回忆|查记忆|人物簿|我的目标|我的画像|看(?:工作|生活)?(?:来源|原文)|#\d+)|约定|上次|改到|哪天|改期|记不清|提醒过|跟.+约了|我和.+说过',
    ).hasMatch(input)) {
      return const RecallPlan(MemoryTool.search);
    }
    return null;
  }
}

String clue(String text) {
  final explicit = RegExp(r'关键词\s*(.+)$').firstMatch(text);
  if (explicit != null) return explicit[1]!.trim();
  return text.replaceAll(
    RegExp(
      r'我答应过谁|我答应谁|我还有什么|还有什么事|有没有|有什么|还需要|答应过|要带什么|上次|最近|周末|回忆|查记忆|记不清|有没|什么|待办|承诺|工作|生活|今天|没办|忘了|漏掉|要准备|要做|没做|事情|改到哪天|后来|我|谁|还|了|吗|呢|的|事|[，。？！?\s]',
    ),
    '',
  );
}
