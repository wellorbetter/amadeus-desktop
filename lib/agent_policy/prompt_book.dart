import 'dart:convert';
import 'package:flutter/services.dart';

/// Only ordinary chat memories enter this prompt. Local vault reads bypass chat.
class PromptBook {
  PromptBook({this.readAsset});
  final Future<String> Function(String)? readAsset;
  final _sections = <String, Future<String>>{};

  Future<String> section(String key) => _sections.putIfAbsent(
    key,
    () => (readAsset ?? rootBundle.loadString)('assets/prompts/$key.md'),
  );

  Future<String> compose({
    required String persona,
    required bool automatic,
    required bool contextual,
    String profile = '',
    String history = '',
    String activity = '',
    List<Map<String, Object?>> memories = const [],
  }) async {
    final parts = [
      await section('identity'),
      persona,
      await section('work-mode'),
    ];
    if (automatic) parts.add(await section('proactive'));
    if (!contextual) {
      parts.add('当前只允许无上下文的生活问候。不要提及工作和过往对话。');
      return parts.join('\n');
    }
    final groups = <String, List<String>>{
      'user-profile': [if (profile.isNotEmpty) profile],
    };
    for (final row in memories.take(3)) {
      final key = switch (row['category']) {
        'goal' => 'goals',
        'relationship' => 'relationships',
        _ => 'user-profile',
      };
      (groups[key] ??= []).add(row['content'] as String);
    }
    for (final group in groups.entries) {
      if (group.value.isEmpty) continue;
      parts.add(await section(group.key));
      parts.add(jsonEncode(group.value));
    }
    if (history.isNotEmpty) parts.add('最近对话，仅作参考\n$history');
    if (activity.trim().isNotEmpty) parts.add('近期活动摘要，仅作参考\n$activity');
    return parts.join('\n');
  }
}
