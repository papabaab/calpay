import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../access/google.dart';

enum DriveProblem implements Exception {
  offline,

  /// The owner has not given access, or has taken it back.
  notAllowed,
  full,
  failed,
}

/// Everything the app asks of Google Drive. Replaced in tests.
///
/// The only thing sent is a backup file, already locked with the owner's
/// password. The access covers the files made by Calpay and no other.
typedef Drive = ({
  /// Google asks the owner on a screen of its own. False: refused.
  Future<bool> Function(String? email) allow,

  /// Returns the ID of the new file. Never asks. Throws a [DriveProblem].
  Future<String> Function(String? email, File file, String name) send,

  /// To the bin of Google Drive, where it stays 30 days.
  Future<void> Function(String? email, String id) discard,
});

final Drive phoneDrive = driveAt(
  Uri.https('www.googleapis.com'),
  token: driveToken,
  forget: forgetDriveToken,
);

/// [server] is another one in tests.
Drive driveAt(
  Uri server, {
  required Future<String?> Function(String? email, {required bool ask}) token,
  required Future<void> Function(String token) forget,
}) {
  /// [work] is tried again once: Google can hand out a token that has expired.
  Future<T> connected<T>(
    String? email,
    Future<T> Function(_Connection drive) work,
  ) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      for (var last = false; ; last = true) {
        final key = await token(email, ask: false);
        if (key == null) throw DriveProblem.notAllowed;
        try {
          // Long: a backup with many photos on a slow connection.
          return await work(
            _Connection(http, server, key),
          ).timeout(const Duration(minutes: 15));
        } on _TokenRefused {
          await forget(key);
          if (last) throw DriveProblem.notAllowed;
        }
      }
    } on DriveProblem {
      rethrow;
    } on FileSystemException {
      throw DriveProblem.failed; // the copy on this phone
    } on IOException {
      throw DriveProblem.offline;
    } on TimeoutException {
      throw DriveProblem.offline;
    } catch (_) {
      throw DriveProblem.failed;
    } finally {
      http.close(force: true);
    }
  }

  return (
    allow: (email) async {
      try {
        return await token(email, ask: true) != null;
      } catch (_) {
        return false;
      }
    },
    send: (email, file, name) =>
        connected(email, (drive) => drive.send(file, name)),
    discard: (email, id) => connected(email, (drive) => drive.discard(id)),
  );
}

class _TokenRefused implements Exception {
  const _TokenRefused();
}

class _Connection {
  _Connection(this._http, this._server, this._token);
  final HttpClient _http;
  final Uri _server;
  final String _token;

  static const _folderName = 'Calpay';
  static const _folderType = 'application/vnd.google-apps.folder';

  Future<String> send(File file, String name) async {
    final size = await file.length();
    final folder = await _folder();
    final (_, headers) = await _ask(
      'POST',
      '/upload/drive/v3/files',
      {'uploadType': 'resumable', 'fields': 'id,size'},
      body: {
        'name': name,
        'parents': [folder],
        'mimeType': 'application/octet-stream',
      },
    );
    final place = headers.value(HttpHeaders.locationHeader);
    if (place == null) throw DriveProblem.failed;
    // The file is read as it goes: with photos it can be large.
    final request = await _http.putUrl(_server.resolve(place));
    request.contentLength = size;
    await request.addStream(file.openRead());
    final (sent, _) = await _answer(await request.close());
    if (sent['size'] != '$size') throw DriveProblem.failed;
    return sent['id'] as String;
  }

  /// Already gone is as good.
  Future<void> discard(String id) => _ask(
    'PATCH',
    '/drive/v3/files/$id',
    {'fields': 'id'},
    body: {'trashed': true},
    goneIsFine: true,
  );

  Future<String> _folder() async {
    final (found, _) = await _ask('GET', '/drive/v3/files', {
      'q':
          "name = '$_folderName' and mimeType = '$_folderType' "
          'and trashed = false',
      'fields': 'files(id)',
    });
    if (found['files'] case [{'id': final String id}, ...]) return id;
    final (made, _) = await _ask(
      'POST',
      '/drive/v3/files',
      {'fields': 'id'},
      body: {'name': _folderName, 'mimeType': _folderType},
    );
    return made['id'] as String;
  }

  Future<(Map<String, Object?>, HttpHeaders)> _ask(
    String method,
    String path,
    Map<String, String> query, {
    Map<String, Object?>? body,
    bool goneIsFine = false,
  }) async {
    final request = await _http.openUrl(
      method,
      _server.replace(path: path, queryParameters: query),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      request.headers.contentType = ContentType.json;
      request.contentLength = bytes.length;
      request.add(bytes);
    }
    return _answer(await request.close(), goneIsFine: goneIsFine);
  }

  Future<(Map<String, Object?>, HttpHeaders)> _answer(
    HttpClientResponse response, {
    bool goneIsFine = false,
  }) async {
    final text = await utf8.decodeStream(response);
    final code = response.statusCode;
    if (code == 401) throw const _TokenRefused();
    if (code == 404 && goneIsFine) {
      return (const <String, Object?>{}, response.headers);
    }
    if (code == 403 && text.contains('storageQuotaExceeded')) {
      throw DriveProblem.full;
    }
    if (code == 403 &&
        text.contains(RegExp('insufficientPermissions|SCOPE_INSUFFICIENT'))) {
      throw DriveProblem.notAllowed;
    }
    if (code != 200 && code != 201) throw DriveProblem.failed;
    return (
      text.isEmpty
          ? <String, Object?>{}
          : jsonDecode(text) as Map<String, Object?>,
      response.headers,
    );
  }
}
