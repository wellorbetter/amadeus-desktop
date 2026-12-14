import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:timepet/services/shared_step.dart';

void main() {
  test(
    'confirmed completion only, no content stored, survives appearance reload',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final directory = Directory.systemTemp.createTempSync();
      addTearDown(() async {
        await server.close(force: true);
        directory.deleteSync(recursive: true);
      });
      final id = 'a' * 32, key = 'b' * 48;
      final file = File('${directory.path}/grant.txt');
      var completions = 0, revoked = false, writable = false;
      server.listen((req) async {
        final response = req.response;
        if (revoked ||
            req.headers.value('x-follow-key') != key ||
            req.uri.path != '/follow/$id') {
          response.statusCode = 403;
        } else {
          if (req.method == 'POST' &&
              req.headers.value('x-confirm') == 'complete' &&
              writable) {
            completions++;
          }
          response.write(
            jsonEncode({
              'id': id,
              'status': completions == 0 ? 'open' : 'done',
              'summary': 'Test import',
              'canFinish': writable,
            }),
          );
        }
        await response.close();
      });
      SharedStepClient fresh() => SharedStepClient(file, port: server.port);
      final client = fresh();
      expect(await client.read(), isNull);
      expect((await client.read(pair: '$id.$key'))!.canFinish, isFalse);
      expect(client.unseen, isTrue);
      client.markSeen();
      expect(file.readAsStringSync(), isNot(contains('Test import')));
      expect(fresh().unseen, isFalse);
      expect((await fresh().read())!.summary, 'Test import');
      expect(completions, 0);
      writable = true;
      expect((await client.read(confirmed: true))!.status, 'done');
      expect((await fresh().read())!.status, 'done');
      expect(completions, 1);
      revoked = true;
      expect(await client.read(), isNull);
      expect(client.paired, isFalse);
      expect(file.existsSync(), isFalse);
    },
  );
}
