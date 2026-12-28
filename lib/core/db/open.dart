import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'database.dart';

/// resetOnError must stay false. The default (true) erases the stored key on
/// any read error, which would make the existing data unreadable for ever.
const keyStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: false),
  // Never in iCloud nor on another iPhone, as on Android: there, a backup of
  // Calpay with its password is what gives the data back.
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

const databaseKeyName = 'database_key';

/// The automatic backup of this phone, with its password. Never in the
/// database: a backup would then hold the password that opens it.
const autoBackupName = 'auto_backup';

/// The database exists but cannot be opened with the key this phone gives us.
/// Nothing has been changed. A new key is never created in its place.
class DatabaseKeyLost implements Exception {
  const DatabaseKeyLost();
}

/// The SQLite build has no encryption: opening would store data in clear.
class EncryptionMissing implements Exception {
  const EncryptionMissing();
}

Future<AppDatabase> openAppDatabase(
  File file, {
  Future<void> Function(AppDatabase db)? onFirstOpen,
}) async {
  final exists = file.existsSync();
  // An iPhone keeps its keys when the app is removed. The key may serve again,
  // but not the password of the backups of someone who has left.
  if (!exists) await keyStorage.delete(key: autoBackupName);
  final key = await _databaseKey(databaseExists: exists);
  final db = AppDatabase(
    NativeDatabase.createInBackground(file, setup: (raw) => applyKey(raw, key)),
    onFirstOpen: onFirstOpen,
  );
  try {
    await db.customSelect('SELECT count(*) FROM settings').get();
    if (!isEncrypted(file)) throw const EncryptionMissing();
    // 16 MB instead of 2. With less, a month of 10 000 entries decrypts the
    // same pages again and again: 300 ms instead of 24 on a Galaxy S21.
    await db.customStatement('PRAGMA cache_size = -16000');
    return db;
  } catch (e) {
    await db.close();
    // The error comes from another isolate, so it may be wrapped.
    if (e.toString().contains('file is not a database')) {
      throw const DatabaseKeyLost();
    }
    rethrow;
  }
}

Future<String> _databaseKey({required bool databaseExists}) async {
  String? key;
  try {
    key = await keyStorage.read(key: databaseKeyName);
  } catch (_) {
    if (databaseExists) throw const DatabaseKeyLost();
    rethrow;
  }
  if (key != null) return key;
  if (databaseExists) throw const DatabaseKeyLost();

  final created = randomKey();
  await storeNewKey(created);
  return created;
}

/// Only when the phone has no key at all. An existing one is never replaced.
Future<void> storeNewKey(String key) async {
  await keyStorage.write(key: databaseKeyName, value: key);
  // Read back before any data depends on it.
  if (await keyStorage.read(key: databaseKeyName) != key) {
    throw const FileSystemException('The database key was not stored');
  }
}

/// What SQLite keeps next to a database while it is in use.
List<String> sideFiles(File file) => [
  for (final end in ['-journal', '-wal', '-shm']) '${file.path}$end',
];

/// The database must be closed. The key goes last: stopped before that, the
/// phone keeps a key that opens nothing, and not data that nothing opens.
Future<void> eraseDatabase(File file) async {
  for (final path in [...sideFiles(file), file.path]) {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
  await keyStorage.delete(key: autoBackupName);
  await keyStorage.delete(key: databaseKeyName);
}

/// 256 random bits in hexadecimal.
String randomKey() {
  final random = Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Must be the first thing done on a connection. "raw:" uses the key as it is,
/// which skips the slow password derivation at every start.
void applyKey(Database db, String hexKey) {
  if (db.select('PRAGMA cipher').isEmpty) throw const EncryptionMissing();
  db.execute("PRAGMA key = 'raw:$hexKey'");
}

/// A database in clear always starts with these 16 bytes.
bool isEncrypted(File file) {
  final raf = file.openSync();
  try {
    return String.fromCharCodes(raf.readSync(16)) != 'SQLite format 3\u0000';
  } finally {
    raf.closeSync();
  }
}
