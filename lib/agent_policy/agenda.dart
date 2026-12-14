import 'dart:io';
import '../people_recall/recall_store.dart';
import '../work_mode/work_mode.dart';

class Agenda {
  Agenda(this.file) : mode = WorkMode(file);
  final File? file;
  final WorkMode mode;

  // Only the local app renders confirmed summaries. No request to the chat API.
  ({int id, bool work, String message})? next(
    DateTime now, {
    required bool work,
    required bool personal,
  }) {
    if (now.hour < 7 || now.hour >= 23 || (!work && !personal)) return null;
    return RecallStore.authorized<
      ({int id, bool work, String message})?
    >(file, (store, _) {
      final row = store.nextAction(
        now,
        work: work && mode.enabled,
        personal: personal,
      );
      if (row == null) return null;
      final isWork = row['work'] == 1;
      final label = isWork ? '工作' : '生活';
      final due = row['due'];
      final time = due == null
          ? ''
          : ' · 约定 ${DateTime.fromMillisecondsSinceEpoch(due).toString().substring(0, 16)}';
      return (
        id: row['id'] as int,
        work: isWork,
        message:
            '$label待办 · ${row["name"]} · ${row["summary"]}$time〔看$label原文 ${row["id"]}〕',
      );
    });
  }
}
