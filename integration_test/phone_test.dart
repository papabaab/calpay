import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/backup/backup.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// Checks that only mean something on Android: real Keystore, real encryption.
/// Run with: flutter test integration_test/phone_test.dart
/// It replaces the installed debug app and ERASES its data. Afterwards, build
/// and install the debug app again: app-debug.apk is then the test build.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() async {
    dir = (await getTemporaryDirectory()).createTempSync('phone_test');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'real key: reopen, unreadable without it, stop when it is lost',
    () async {
      final file = File('${dir.path}/t.db');
      final watch = Stopwatch()..start();
      final saved = await keyStorage.read(key: databaseKeyName);
      final firstRead = watch.elapsedMilliseconds;
      addTearDown(() async {
        if (saved != null) {
          await keyStorage.write(key: databaseKeyName, value: saved);
        } else {
          await keyStorage.delete(key: databaseKeyName);
        }
      });
      await keyStorage.delete(key: databaseKeyName);

      watch.reset();
      var db = await openAppDatabase(
        file,
        onFirstOpen: (db) => addStarterData(
          db,
          lookupAppLocalizations(const Locale('fr')),
          sampleAccounts: true,
        ),
      );
      final create = watch.elapsedMilliseconds;
      var repo = EntryRepository(db);
      final account = (await repo.watchAccountNames().first).first;
      await repo.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: account.id,
          amount: 2500,
          occurredOn: Day.of(DateTime.now()),
        ),
      );
      await db.close();

      watch.reset();
      db = await openAppDatabase(file);
      final reopen = watch.elapsedMilliseconds;
      repo = EntryRepository(db);
      final month = Period.containing(PeriodKind.month, Day.of(DateTime.now()));
      expect((await repo.watchDays(month).first).single.moneyOut, 2500);
      await db.close();
      expect(isEncrypted(file), isTrue);

      final before = file.readAsBytesSync();
      await keyStorage.delete(key: databaseKeyName);
      await expectLater(openAppDatabase(file), throwsA(isA<DatabaseKeyLost>()));
      expect(await keyStorage.read(key: databaseKeyName), isNull);
      expect(file.readAsBytesSync(), before);
      // ignore: avoid_print
      print(
        'RESULT start: key storage $firstRead ms, new database $create ms, '
        'existing database $reopen ms',
      );
    },
  );

  test('backup and restore, with 50 photos of 200 KB', () async {
    final file = File('${dir.path}/calpay.db');
    final random = Random(1);
    final photo = Uint8List.fromList(
      List.generate(200 * 1024, (_) => random.nextInt(256)),
    );
    final saved = await keyStorage.read(key: databaseKeyName);
    addTearDown(() async {
      if (saved == null) await keyStorage.delete(key: databaseKeyName);
    });
    var db = await openAppDatabase(file);
    await db.customStatement('CREATE TABLE test_images (image BLOB)');
    for (var i = 0; i < 50; i++) {
      await db.customStatement('INSERT INTO test_images VALUES (?)', [photo]);
    }
    final watch = Stopwatch()..start();
    final backup = await createBackup(
      db,
      dir,
      password: 'essai du 26 décembre',
      today: Day.of(DateTime.now()),
    );
    final create = watch.elapsedMilliseconds;
    final kept = await backup.copy('${dir.path}/kept.calpay');
    await cleanBackupFiles(dir);
    await db.customStatement('DELETE FROM test_images');

    watch.reset();
    final restored = await prepareRestore(
      kept,
      dir,
      password: 'essai du 26 décembre',
      google: (id: 'x', email: null),
    );
    await db.close();
    await replaceData(restored, file);
    final restore = watch.elapsedMilliseconds;
    db = await openAppDatabase(file);
    final photos = await db.customSelect('SELECT image FROM test_images').get();
    expect(photos, hasLength(50));
    expect(photos.last.read<Uint8List>('image'), photo);
    await db.close();
    expect(isEncrypted(kept), isTrue);
    expect(dir.listSync().map((f) => f.uri.pathSegments.last).toSet(), {
      'calpay.db',
      'kept.calpay',
    });
    // ignore: avoid_print
    print(
      'RESULT backup ${kept.lengthSync() ~/ 1024} KB: '
      'create $create ms, restore $restore ms',
    );
  });
}
