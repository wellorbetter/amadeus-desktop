import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The local lease is independent of appearance, chat history and AI requests.
class SharedStepClient {
  SharedStepClient(this.file, {this.port = 47882}) {
    if (file.existsSync()) {
      final saved = file.readAsLinesSync();
      if (saved.isNotEmpty && valid(saved.first)) {
        _code = saved.first;
        if (saved.length > 1) _seen = saved[1];
      }
    }
  }

  final File file;
  final int port;
  String? _code, _seen;
  bool get paired => _code != null;
  String? get leaseId => _code?.split('.').first;
  bool get unseen => paired && _seen != _code!.split('.').first;
  static bool valid(String code) =>
      RegExp(r'^[a-f0-9]{32}\.[a-f0-9]{48}$').hasMatch(code);

  void _save() {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('$_code\n${_seen ?? ""}', flush: true);
  }

  void markSeen() {
    if (!paired) return;
    _seen = _code!.split('.').first;
    _save();
  }

  void disconnect() {
    _code = null;
    if (file.existsSync()) file.deleteSync();
  }

  Future<SharedStep?> read({String? pair, bool confirmed = false, bool snooze = false}) async {
    final code = pair ?? _code;
    if (code == null || !valid(code) || confirmed && snooze || pair != null && (confirmed || snooze)) return null;
    final parts = code.split('.');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2)
      ..findProxy = (_) => 'DIRECT';
    try {
      final url = Uri.parse('http://127.0.0.1:$port/follow/${parts.first}');
      final request = await client.openUrl(confirmed || snooze ? 'POST' : 'GET', url);
      request.followRedirects = false;
      request.headers.set('x-follow-key', parts.last);
      if (confirmed) request.headers.set('x-confirm', 'complete');
      if (snooze) request.headers.set('x-confirm', 'snooze');
      final response = await request.close().timeout(
        const Duration(seconds: 3),
      );
      if (response.statusCode == 403 && pair == null && code == _code) {
        disconnect();
      }
      if (response.statusCode != 200) return null;
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 3));
      if (pair == null && _code != code) return null;
      final result = jsonDecode(raw);
      if (result is! Map ||
          result['id'] != parts.first ||
          !['done', 'open', 'waiting'].contains(result['status'])) {
        return null;
      }
      final status = result['status'] as String;
      if (status == 'open' && result['summary'] is! String) return null;
      if (pair != null) {
        _code = pair;
        _save();
      }
      return SharedStep(
        status,
        status == 'open' ? result['summary'] : '',
        result['canFinish'] == true,
        canSnooze: result['canSnooze'] == true,
        id: parts.first,
      );
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

class SharedStep {
  const SharedStep(this.status, this.summary, this.canFinish,{this.canSnooze=false,this.id=''});
  final String id;
  final bool canSnooze;
  final String status, summary;
  final bool canFinish;
}
