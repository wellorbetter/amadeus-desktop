import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/action_review/action_review.dart';
import 'package:timepet/services/shared_step.dart';

void main() {
  test(
    'preview change, explicit delay, read back and permission denial',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final id = 'd' * 32;
      var summary = 'Preview', status = 'open', writes = 0, reads = 0;
      server.listen((r) async {
        if (r.method == 'POST') {
          expect(r.headers.value('x-confirm'), 'snooze');
          writes++;
          status = 'waiting';
        } else {
          reads++;
        }
        r.response.write(
          jsonEncode({
            'id': id,
            'status': status,
            'summary': summary,
            'canSnooze': true,
          }),
        );
        await r.response.close();
      });
      final client = SharedStepClient(
        File('${dir.path}/pair.txt'),
        port: server.port,
      );
      final item = (await client.read(pair: '$id.${"f" * 48}'))!;
      expect(await runConfirmed(client, item, SharedAction.complete), isNull);
      summary = 'new';
      expect(await runConfirmed(client, item, SharedAction.snooze), isNull);
      expect(writes, 0);
      final next = (await client.read())!;
      expect(
        (await runConfirmed(client, next, SharedAction.snooze))!.status,
        'waiting',
      );
      expect(writes, 1);
      expect(reads, 5);
      expect(
        SharedAction.snooze.allowed(const SharedStep('open', '', true)),
        isFalse,
      );
    },
  );
}
