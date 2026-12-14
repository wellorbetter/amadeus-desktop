import 'dart:io';
import '../people_recall/recall_store.dart';

/// The marker only contains an on/off decision, never a project name.
class WorkMode {
  WorkMode(this.vault);
  final File? vault;
  bool get enabled =>
      vault != null &&
      File('${vault!.parent.path}/work-mode.enabled').existsSync();

  bool mayDeliver({required bool startedWithWork}) =>
      !startedWithWork || enabled;

  String? reminder(DateTime now) {
    if (!enabled || now.hour < 7 || now.hour >= 23) return null;
    return RecallStore.authorized<String?>(vault, (store, _) {
      final row = store.nextAction(now, work: true, personal: false);
      if (row == null) return null;
      return '工作待办 · ${row["name"]} · ${row["summary"]}〔看工作原文 ${row["id"]}〕';
    });
  }
}
