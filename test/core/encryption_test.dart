import 'dart:io';

import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('calpay_test');
    file = File('${dir.path}/calpay.db');
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> put(AppDatabase db, String value) => db
      .into(db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: 'k', value: value));
  Future<String> get(AppDatabase db) async =>
      (await db.select(db.settings).getSingle()).value;

  test('data survives a restart and is unreadable without the key', () async {
    var db = await openAppDatabase(file);
    await put(db, 'Boulangerie du coin');
    await db.close();
    db = await openAppDatabase(file);
    expect(await get(db), 'Boulangerie du coin');
    await db.close();

    expect(isEncrypted(file), isTrue);
    final bytes = String.fromCharCodes(file.readAsBytesSync());
    expect(bytes.contains('Boulangerie'), isFalse);
    expect(bytes.contains('CREATE TABLE'), isFalse);
    final raw = sql.sqlite3.open(file.path);
    expect(() => raw.select('SELECT * FROM settings'), throwsA(anything));
    raw.close();
  });

  test('a lost key stops the app and changes nothing', () async {
    final db = await openAppDatabase(file);
    await put(db, 'x');
    await db.close();
    final before = file.readAsBytesSync();

    await keyStorage.delete(key: databaseKeyName);
    await expectLater(openAppDatabase(file), throwsA(isA<DatabaseKeyLost>()));
    expect(await keyStorage.read(key: databaseKeyName), isNull);

    await keyStorage.write(key: databaseKeyName, value: randomKey());
    await expectLater(openAppDatabase(file), throwsA(isA<DatabaseKeyLost>()));
    expect(file.readAsBytesSync(), before);
  });

  test('the key storage never erases itself on an error', () {
    // The library's default is true, which would destroy the database key.
    expect(keyStorage.aOptions.toMap()['resetOnError'], 'false');
  });
}
