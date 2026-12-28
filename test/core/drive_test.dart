import 'dart:convert';
import 'dart:io';

import 'package:calpay/features/backup/drive.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real requests, against a small stand-in for Google Drive.
void main() {
  late HttpServer server;
  late int port;
  late File file;
  late List<String> asked;
  late Map<String, Object?>? created;
  late List<int> received;
  late List<String?> tokens;
  late List<String> forgotten;

  /// Returns true when it has answered in place of the stand-in.
  late Future<bool> Function(HttpRequest request) before;
  late bool folderExists;

  Drive drive() => driveAt(
    Uri.parse('http://localhost:$port'),
    token: (_, {required ask}) async =>
        tokens.length > 1 ? tokens.removeAt(0) : tokens.first,
    forget: (token) async => forgotten.add(token),
  );

  Future<void> refuse(HttpRequest r, int code, [String reason = '']) async {
    r.response
      ..statusCode = code
      ..write(
        jsonEncode({
          'error': {
            'errors': [
              {'reason': reason},
            ],
          },
        }),
      );
    await r.response.close();
  }

  setUp(() async {
    // The test tool answers 400 to everything instead of connecting.
    HttpOverrides.global = null;
    final dir = Directory.systemTemp.createTempSync('calpay_drive');
    addTearDown(() => dir.deleteSync(recursive: true));
    file = File('${dir.path}/copy')
      ..writeAsBytesSync(List.generate(300000, (i) => i % 251));
    asked = [];
    received = [];
    created = null;
    tokens = ['good'];
    forgotten = [];
    folderExists = true;
    before = (_) async => false;
    server = await HttpServer.bind('localhost', 0);
    port = server.port;
    addTearDown(() => server.close(force: true));
    server.listen((r) async {
      asked.add('${r.method} ${r.uri.path}');
      if (await before(r)) return;
      if (r.method != 'PUT' &&
          r.headers.value('authorization') != 'Bearer good') {
        return refuse(r, 401);
      }
      final bytes = await r.fold(<int>[], (all, part) => all..addAll(part));
      final Map<String, Object?> answer;
      switch ((r.method, r.uri.path)) {
        case ('GET', '/drive/v3/files'):
          answer = {
            'files': [
              if (folderExists) {'id': 'folder'},
            ],
          };
        case ('POST', '/drive/v3/files'):
          answer = {'id': 'new-folder'};
        case ('POST', '/upload/drive/v3/files'):
          created = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
          r.response.headers.set('location', 'http://localhost:$port/session');
          return r.response.close();
        case ('PUT', '/session'):
          received = bytes;
          answer = {'id': 'file-1', 'size': '${bytes.length}'};
        case ('PATCH', '/drive/v3/files/file-1'):
          expect(jsonDecode(utf8.decode(bytes)), {'trashed': true});
          answer = {'id': 'file-1'};
        default:
          return refuse(r, 404);
      }
      r.response.write(jsonEncode(answer));
      await r.response.close();
    });
  });

  Future<String> send() => drive().send('a@b.c', file, 'Calpay.calpay');

  test('the whole file arrives, in the folder of Calpay', () async {
    expect(await send(), 'file-1');
    expect(received, file.readAsBytesSync());
    expect(created, containsPair('name', 'Calpay.calpay'));
    expect(created, containsPair('parents', ['folder']));
    folderExists = false;
    await send();
    expect(created, containsPair('parents', ['new-folder']));
  });

  test('a token that has expired is replaced once', () async {
    tokens = ['old', 'good'];
    expect(await send(), 'file-1');
    expect(forgotten, ['old']);
    tokens = ['old'];
    await expectLater(send(), throwsA(DriveProblem.notAllowed));
  });

  test('each problem has its own name', () async {
    tokens = [null];
    await expectLater(send(), throwsA(DriveProblem.notAllowed));
    expect(asked, isEmpty); // nothing is sent without an agreement
    tokens = ['good'];
    for (final (code, reason, problem) in [
      (403, 'storageQuotaExceeded', DriveProblem.full),
      (403, 'insufficientPermissions', DriveProblem.notAllowed),
      (403, 'rateLimitExceeded', DriveProblem.failed),
      (500, '', DriveProblem.failed),
    ]) {
      before = (r) async {
        await refuse(r, code, reason);
        return true;
      };
      await expectLater(send(), throwsA(problem), reason: reason);
    }
    // Received in part only.
    before = (r) async {
      if (r.method != 'PUT') return false;
      await r.drain<void>();
      r.response.write(jsonEncode({'id': 'file-1', 'size': '12'}));
      await r.response.close();
      return true;
    };
    await expectLater(send(), throwsA(DriveProblem.failed));
    await server.close(force: true);
    await expectLater(send(), throwsA(DriveProblem.offline));
  });

  test('to the bin, and already gone is as good', () async {
    await drive().discard('a@b.c', 'file-1');
    await drive().discard('a@b.c', 'gone');
  });
}
