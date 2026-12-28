import 'dart:io';
import 'dart:isolate';

import 'package:drift/native.dart';
import 'package:path/path.dart' show basename;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../core/data/owner_repository.dart';
import '../../core/db/database.dart';
import '../../core/db/open.dart';
import '../../core/money/period.dart';

enum RestoreProblem implements Exception {
  /// Also a file that is not a backup: nothing tells them apart.
  wrongPassword,
  damaged,
  newerVersion,
}

const minPasswordLength = 10;

/// How many times the password is hashed, to slow down guessing. Part of the
/// file format: with another number, existing backups no longer open.
const _passwordRounds = 600000;

// Working files, next to the database so that a rename can put one in place.
// Both are encrypted from their first byte.
const _backupName = 'backup.tmp';
const _restoreName = 'restore.tmp';

File _work(Directory folder, String name) => File('${folder.path}/$name');

/// Removes what a stopped backup or restore left behind.
Future<void> cleanBackupFiles(Directory folder) async {
  for (final name in [_backupName, _restoreName]) {
    await _bestEffort(() => _delete(_work(folder, name)));
  }
}

/// Where the phone puts the copies of the files and photos that are chosen.
Future<Directory> pickedFilesFolder() async =>
    Platform.isIOS ? Directory.systemTemp : await getTemporaryDirectory();

/// Copies that the phone's file and photo choices make for the app, not the
/// owner's files. Nothing protects them, so they go at once. A chosen file is
/// in a folder of its own, and a new photo has a random name. On iPhone the names
/// are others, and a chosen file is removed by the restore.
final _pickedCopy = RegExp(
  r'^(file_dialog-|[0-9a-f]{8}-[0-9a-f]{4}-|image_picker_)|\.calpay$',
);

Future<void> cleanPickedFiles(Directory cache) => _bestEffort(() async {
  await for (final copy in cache.list()) {
    if (_pickedCopy.hasMatch(basename(copy.path))) {
      await _bestEffort(() => copy.delete(recursive: true));
    }
  }
});

/// The end of a restore and the start of the app can clean at the same time,
/// and Android empties the cache when it wants. Neither may stop the app.
Future<void> _bestEffort(Future<void> Function() clean) async {
  try {
    await clean();
  } on FileSystemException catch (_) {}
}

Future<void> _delete(File file) async {
  for (final path in [file.path, ...sideFiles(file)]) {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}

/// A copy of everything, locked with [password], reopened and checked.
/// The caller deletes it once saved elsewhere, with [cleanBackupFiles].
Future<File> createBackup(
  AppDatabase db,
  Directory folder, {
  required String password,
  required Day today,
}) async {
  final file = _work(folder, _backupName);
  await _delete(file);
  await db.customStatement('VACUUM INTO ?', [file.path]);
  final key = (await keyStorage.read(key: databaseKeyName))!;
  await _inBackground(_seal, (file.path, key, password, today.iso));
  if (!isEncrypted(file)) throw const EncryptionMissing();
  return file;
}

/// Turns [backup] into a database for this phone, without touching the current
/// one. Throws a [RestoreProblem] if it cannot be used.
Future<File> prepareRestore(
  File backup,
  Directory folder, {
  required String password,
  required GoogleAccount? google,
}) async {
  final file = _work(folder, _restoreName);
  await _delete(file);
  await backup.copy(file.path);
  // The phone keeps its key: only one file changes, so stopping at any moment
  // leaves either the old data or the new. If reading it fails, so does this.
  final stored = await keyStorage.read(key: databaseKeyName);
  final key = stored ?? randomKey();
  await _inBackground(_unseal, (file.path, key, password, ''));

  // Opened as the app will: an older version is upgraded here, not later.
  final db = AppDatabase(
    NativeDatabase.createInBackground(file, setup: (raw) => applyKey(raw, key)),
  );
  try {
    final owner = OwnerRepository(db);
    await owner.nextStep();
    if (google != null) await owner.link(google);
  } finally {
    await db.close();
  }
  if (!isEncrypted(file)) throw const EncryptionMissing();
  if (stored == null) await storeNewKey(key);
  return file;
}

/// The database must be closed. One rename: there is no moment without data.
Future<void> replaceData(File restored, File data) async {
  // Left by a crash, it would be applied to the restored file.
  for (final path in sideFiles(data)) {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
  await restored.rename(data.path);
}

typedef _Job = (String path, String key, String password, String today);

// Alone in its function: a closure sent to an isolate takes along everything
// around it, such as the open database.
Future<void> _inBackground(void Function(_Job) work, _Job job) =>
    Isolate.run(() => work(job));

void _seal(_Job job) {
  final (path, key, password, today) = job;
  late final Map<String, int> before;
  _open(path, (db) {
    applyKey(db, key);
    for (final key in OwnerRepository.phoneOnlyKeys) {
      db.execute('DELETE FROM settings WHERE key = ?', [key]);
    }
    db.execute('INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)', [
      OwnerRepository.lastBackupKey,
      today,
    ]);
    before = _rows(db);
    db.execute('PRAGMA kdf_iter = $_passwordRounds');
    db.execute('PRAGMA rekey = ${_quoted(password)}');
  });
  _open(path, (db) {
    _usePassword(db, password);
    _check(db);
    if (_rows(db).toString() != before.toString()) throw RestoreProblem.damaged;
  });
}

void _unseal(_Job job) {
  final (path, key, password, _) = job;
  _open(path, (db) {
    _usePassword(db, password);
    final int version;
    try {
      version = db.userVersion;
      db.select('SELECT count(*) FROM sqlite_master');
    } on SqliteException catch (e) {
      // 26: not a database, once read with this password. 11: corrupt, so the
      // password was right.
      if (e.resultCode == 26) throw RestoreProblem.wrongPassword;
      if (e.resultCode == 11) throw RestoreProblem.damaged;
      rethrow;
    }
    if (version == 0) throw RestoreProblem.wrongPassword; // an empty file
    if (version > AppDatabase.currentVersion) throw RestoreProblem.newerVersion;
    try {
      _check(db);
      _rows(db);
    } on SqliteException catch (e) {
      // Anything else, such as a full storage, says nothing about the file.
      if (e.resultCode == 11 || e.resultCode == 26) {
        throw RestoreProblem.damaged;
      }
      rethrow;
    }
    db.execute("PRAGMA rekey = 'raw:$key'");
  });
}

void _open(String path, void Function(Database) use) {
  final db = sqlite3.open(path);
  try {
    use(db);
  } finally {
    db.close();
  }
}

void _usePassword(Database db, String password) {
  if (db.select('PRAGMA cipher').isEmpty) throw const EncryptionMissing();
  db.execute('PRAGMA kdf_iter = $_passwordRounds');
  db.execute('PRAGMA key = ${_quoted(password)}');
}

void _check(Database db) {
  final result = db.select('PRAGMA integrity_check').first.values.single;
  if (result != 'ok' || db.select('PRAGMA foreign_key_check').isNotEmpty) {
    throw RestoreProblem.damaged;
  }
}

Map<String, int> _rows(Database db) => {
  for (final table in db.select(
    "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
  ))
    table['name'] as String:
        db
                .select('SELECT count(*) FROM "${table['name']}"')
                .single
                .values
                .single
            as int,
};

String _quoted(String text) => "'${text.replaceAll("'", "''")}'";
