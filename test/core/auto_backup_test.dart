import 'dart:io';

import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/providers.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/access/setup.dart';
import 'package:calpay/features/backup/auto.dart';
import 'package:calpay/features/backup/backup.dart';
import 'package:calpay/features/backup/backup_section.dart';
import 'package:calpay/features/backup/drive.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

const password = 'motdepasse 2026';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late File data;
  late AppDatabase db;
  late ProviderContainer app;
  late DateTime now;
  late bool online, allowed;
  late int askedOwner;
  late List<File> sent;
  late List<String> binned;
  late Future<void> Function() onSend;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('calpay_auto');
    final phone = Directory('${root.path}/phone')..createSync();
    data = File('${phone.path}/calpay.db');
    FlutterSecureStorage.setMockInitialValues({});
    db = await openAppDatabase(
      data,
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: true,
      ),
    );
    await OwnerRepository(db).link((id: 'g', email: 'owner@example.com'));
    now = DateTime(2026, 12, 28, 9);
    online = allowed = true;
    askedOwner = 0;
    sent = [];
    binned = [];
    onSend = () async {};
    app = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
        dataFileProvider.overrideWithValue(() async => data),
        googleProvider.overrideWithValue((
          ask: () async => throw StateError('not expected'),
          leave: () async {},
          online: () async => online,
        )),
        driveProvider.overrideWithValue((
          allow: (email) async {
            expect(email, 'owner@example.com');
            askedOwner++;
            return allowed;
          },
          send: (_, file, name) async {
            expect(isEncrypted(file), isTrue);
            await onSend();
            sent.add(await file.copy('${root.path}/${sent.length} $name'));
            return 'id-${sent.length}';
          },
          discard: (_, id) async => binned.add(id),
        )),
      ],
    );
    addTearDown(() async {
      app.dispose();
      await db.close();
      root.deleteSync(recursive: true);
    });
  });

  AutoBackup auto() => app.read(autoBackupProvider.notifier);
  Future<AutoState?> state() => app.read(autoBackupProvider.future);
  Future<void> open(DateTime day) {
    now = day;
    app.invalidate(todayProvider);
    return auto().run();
  }

  Future<String?> kept() => keyStorage.read(key: autoBackupName);

  test('turned on: a first backup leaves, and the password opens it', () async {
    await state();
    await auto().turnOn(7, password);
    expect((await state())!.every, 7);
    expect(sent.single.path, endsWith('Calpay 2026-12-28.calpay'));
    expect(
      (await OwnerRepository(db).watchBackup().first).last,
      Day(2026, 12, 28),
    );
    // Neither the password nor the schedule is in the file.
    final other = Directory('${root.path}/other')..createSync();
    final restored = await prepareRestore(
      sent.single,
      other,
      password: password,
      google: null,
    );
    expect(isEncrypted(restored), isTrue);
    final rows = await db.customSelect('SELECT * FROM settings').get();
    expect('${rows.map((r) => r.data)}', isNot(contains(password)));
    // Nothing is left next to the data.
    expect(Directory('${data.parent.path}/auto').existsSync(), isFalse);
  });

  test('data gone, as after a removal on iPhone: the password too', () async {
    await keyStorage.write(key: autoBackupName, value: 'left');
    final file = File('${root.path}/new.db');
    await (await openAppDatabase(file)).close();
    expect(await kept(), isNull);
    await keyStorage.write(key: autoBackupName, value: 'current');
    await (await openAppDatabase(file)).close();
    expect(await kept(), 'current');
  });

  test('nothing is kept until the first one is sent', () async {
    await state();
    allowed = false;
    await expectLater(
      auto().turnOn(7, password),
      throwsA(DriveProblem.notAllowed),
    );
    allowed = true;
    online = false;
    await expectLater(
      auto().turnOn(7, password),
      throwsA(DriveProblem.offline),
    );
    online = true;
    onSend = () async => throw DriveProblem.full;
    await expectLater(auto().turnOn(7, password), throwsA(DriveProblem.full));
    expect(await kept(), isNull);
    expect(await state(), isNull);
  });

  test('sent when due, once, and never asks at an unlock', () async {
    await state();
    await auto().turnOn(7, password);
    await open(DateTime(2027, 1, 3, 23));
    expect(sent, hasLength(1));
    // Two unlocks at the same time.
    now = DateTime(2027, 1, 4);
    app.invalidate(todayProvider);
    await Future.wait([auto().run(), auto().run()]);
    await auto().run();
    expect(sent, hasLength(2));
    expect(askedOwner, 1); // when turned on
    // Every day from now on, so already due the next day.
    await auto().setEvery(1);
    await open(DateTime(2027, 1, 5));
    expect(sent, hasLength(3));
    // The phone's clock was wrong.
    await open(DateTime(2026, 12, 1));
    expect(sent, hasLength(4));
  });

  test('no Google account known: nothing leaves until it is asked', () async {
    await state();
    await auto().turnOn(1, password);
    await OwnerRepository(db).unlink();
    await open(DateTime(2027, 1, 5, 9));
    expect(sent, hasLength(1));
    expect((await state())!.problem, DriveProblem.notAllowed);
  });

  test('a failure is told, changes no date, and is tried again', () async {
    await state();
    await auto().turnOn(1, password);
    onSend = () async => throw DriveProblem.notAllowed;
    await open(DateTime(2026, 12, 30));
    var s = (await state())!;
    expect(s.problem, DriveProblem.notAllowed);
    expect(s.last, Day(2026, 12, 28));
    expect(s.isLate(Day(2027, 1, 5)), isFalse);
    expect(s.isLate(Day(2027, 1, 6)), isTrue);
    onSend = () async {};
    await auto().run(retry: true);
    s = (await state())!;
    expect(s.problem, isNull);
    expect(s.last, Day(2026, 12, 30));
    expect(askedOwner, 2);
  });

  test('five are kept, and only its own files go to the bin', () async {
    await state();
    await auto().turnOn(1, password);
    for (var day = 1; day <= 6; day++) {
      await open(DateTime(2027, 1, day));
    }
    expect(sent, hasLength(7));
    expect(binned, ['id-1', 'id-2']);
  });

  test('turned off or erased while sending: the password is gone', () async {
    await state();
    await auto().turnOn(1, password);
    onSend = auto().turnOff;
    await open(DateTime(2027, 1, 1));
    expect(await kept(), isNull);
    expect(await state(), isNull);

    onSend = () async {};
    await auto().turnOn(1, password);
    expect(await kept(), contains(password));
    final empty = File('${root.path}/nothing.db');
    await eraseDatabase(empty);
    expect(await kept(), isNull);
  });
}
