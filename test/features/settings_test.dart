import 'dart:async';
import 'dart:io';

import 'package:calpay/app/app.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/features/access/google.dart';
import 'package:calpay/features/access/lock.dart';
import 'package:calpay/features/plan/reminders.dart';
import 'package:calpay/features/settings/update.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final locked = find.byIcon(Icons.lock_outline);
  final unlink = find.text('Dissocier Google');
  final eraseAll = find.text('Effacer toutes les données');
  const other = (id: 'google-2', email: 'other@example.com');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<TestApp> settings(
    WidgetTester tester, {
    String language = 'fr',
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    final app = await TestApp.start(
      tester,
      language: language,
      textScale: textScale,
      size: size,
    );
    await tap(tester, find.byIcon(Icons.tune_rounded));
    return app;
  }

  testWidgets('unlinked: Google forgotten, backups stopped, app still open', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'auto_backup':
          '{"every":7,"last":"2026-12-25","sent":["a"],"password":"secret"}',
    });
    final app = await settings(tester);
    app.leaveGoogle = () => throw StateError('Google is broken');
    expect(find.text('owner@example.com'), findsOneWidget);
    await tap(tester, unlink);
    await tap(tester, find.text('Annuler'));
    expect(find.text('owner@example.com'), findsOneWidget);

    await tap(tester, unlink);
    await tap(tester, find.widgetWithText(FilledButton, 'Dissocier Google'));
    expect(app.leftGoogle, 1);
    expect(find.text('owner@example.com'), findsNothing);
    expect(unlink, findsNothing);
    expect(find.text('Jamais'), findsOneWidget);
    expect(await keyStorage.read(key: autoBackupName), isNull);
    await app.open();
    await tap(tester, locked);
    expect(find.text('Cashflow'), findsWidgets);
  });

  testWidgets('signed out before the update: the data opens, not Google', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    await app.run(
      () => app.db.customStatement(
        "INSERT INTO settings (key, value) VALUES ('signed_out', '1')",
      ),
    );
    await app.open();
    await tap(tester, locked);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    expect(find.text('owner@example.com'), findsNothing);
    expect(await app.run(OwnerRepository(app.db).google), isNull);
  });

  testWidgets('no account yet: turning on the backup asks for one', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final app = await TestApp.start(tester, signedIn: false);
    final asked = <String?>[];
    app
      ..google = SignInProblem.stopped
      ..drive = (
        allow: (email) async {
          asked.add(email);
          return false;
        },
        send: app.drive.send,
        discard: app.drive.discard,
      );
    await tap(tester, find.byIcon(Icons.tune_rounded));
    expect(find.text('Compte Google'), findsNothing);
    await tap(tester, find.text('Jamais'));
    await tap(tester, find.text('Chaque semaine'));
    for (final field in [
      find.byType(TextField).first,
      find.byType(TextField).last,
    ]) {
      await tester.enterText(field, 'motdepasse 2026');
    }
    await settle(tester);
    final send = find.widgetWithText(FilledButton, 'Activer et envoyer');
    await tap(tester, send);
    await settle(tester);
    expect(find.textContaining('n’a pas donné accès'), findsOneWidget);
    expect(asked, isEmpty);
    app.google = other;
    await tap(tester, send);
    await settle(tester);
    expect(asked, ['other@example.com']);
    // Refused: the account is not kept.
    expect(await app.run(OwnerRepository(app.db).google), isNull);
  });

  testWidgets('from Settings, the erase panel goes away on lock', (
    tester,
  ) async {
    final app = await settings(tester);
    await tap(tester, eraseAll);
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.text('Garder mes données'), findsNothing);
    expect(locked, findsOneWidget);
  });

  testWidgets('automatic backup: Google asks, and a problem is told', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final app = await settings(tester);
    var asked = 0;
    app.drive = (
      allow: (email) async {
        asked++;
        expect(email, 'owner@example.com');
        // Google's screen hides Calpay, for longer than the lock allows.
        await app.leaveFor(const Duration(minutes: 5), settled: false);
        return false;
      },
      send: app.drive.send,
      discard: app.drive.discard,
    );
    Future<void> choose(String what) async {
      await tap(tester, find.text('Jamais'));
      await tap(tester, find.text(what));
    }

    // Given up: the menu says what is true.
    await choose('Chaque jour');
    await tap(tester, find.text('Annuler'));
    expect(find.text('Jamais'), findsOneWidget);

    await choose('Chaque semaine');
    final send = find.widgetWithText(FilledButton, 'Activer et envoyer');
    await tester.enterText(find.byType(TextField).first, 'motdepasse 2026');
    await tester.enterText(find.byType(TextField).last, 'motdepasse 2027');
    await settle(tester);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'motdepasse 2026');
    await settle(tester);
    await tap(tester, send);
    expect(asked, 1);
    await settle(tester);
    expect(find.textContaining('n’a pas donné accès'), findsOneWidget);
    expect(locked, findsNothing);
  });

  testWidgets('automatic backup late: the first page says so', (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'auto_backup':
          '{"every":7,"last":"2026-12-01","sent":["a"],"password":"secret"}',
    });
    final app = await TestApp.start(tester);
    app.online = false;
    expect(find.textContaining('ne passe plus'), findsOneWidget);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    expect(find.text('Chaque semaine'), findsOneWidget);
    await tap(tester, find.text('Réessayer'));
    expect(find.textContaining('Pas d’accès à Internet'), findsOneWidget);
    await tap(tester, find.text('Chaque semaine'));
    await tap(tester, find.text('Jamais'));
    expect(find.textContaining('Dernier envoi'), findsNothing);
    expect(await keyStorage.read(key: autoBackupName), isNull);
  });

  testWidgets('the time before the lock can be chosen, and is kept', (
    tester,
  ) async {
    final app = await settings(tester);
    Future<void> unlock() async {
      await tap(tester, locked);
      await tap(tester, find.byIcon(Icons.tune_rounded));
    }

    await tap(tester, find.text('Après 1 min')); // as before the choice
    expect(find.text('Après 30 min'), findsOneWidget);
    await tap(tester, find.text('Après 5 min'));
    await app.leaveFor(const Duration(minutes: 4, seconds: 59));
    expect(locked, findsNothing);
    await app.leaveFor(const Duration(minutes: 5));
    expect(locked, findsOneWidget);

    // Kept once the app is closed, which still locks it.
    await app.open();
    expect(locked, findsOneWidget);
    await unlock();
    expect(find.text('Après 5 min'), findsOneWidget);
    await app.leaveFor(const Duration(minutes: 4));
    expect(locked, findsNothing);
    await app.leaveFor(const Duration(hours: -1)); // the clock was changed
    expect(locked, findsOneWidget);

    await unlock();
    await tap(tester, find.text('Après 5 min'));
    await tap(tester, find.text('Immédiatement'));
    await app.leaveFor(Duration.zero);
    expect(locked, findsOneWidget);

    // Android asks for the PIN on a screen of its own, which hides Calpay. The
    // answer can come before Calpay is back in sight.
    await app.leaveFor(
      Duration.zero,
      beforeReturn: () => ProviderScope.containerOf(tester.element(locked))
          .read(lockProvider.notifier)
          .unlock(lookupAppLocalizations(const Locale('fr'))),
    );
    expect(locked, findsNothing);

    // A value that Calpay does not offer never leaves it open.
    await app.run(() => OwnerRepository(app.db).setLockDelay(99999));
    await app.open();
    await unlock();
    expect(find.text('Après 1 min'), findsOneWidget);
  });

  testWidgets('the language can be chosen, and is kept', (tester) async {
    final app = await settings(tester);
    await tap(tester, find.text('English'));
    expect(find.text('Settings'), findsOneWidget);
    await app.open();
    expect(find.text('Unlock'), findsOneWidget);
    await tap(tester, locked);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    await tap(tester, find.text('Français'));
    expect(find.text('Réglages'), findsOneWidget);
  });

  for (final language in ['fr', 'en']) {
    testWidgets('small screen and large text: $language', (tester) async {
      // Any overflow fails the test.
      await settings(
        tester,
        language: language,
        textScale: 2,
        size: const Size(320, 568),
      );
      final t = lookupAppLocalizations(Locale(language));
      await tap(tester, find.text(t.autoBackupOff));
      await tap(tester, find.text(t.everyMonth));
      await tap(tester, find.text(t.cancel));
      await tap(tester, find.text(t.eraseAll));
      await tap(tester, find.text(t.keepData));
      await tap(tester, find.text(t.unlinkGoogle));
      await tap(tester, find.widgetWithText(FilledButton, t.unlinkGoogle));
      expect(find.text(t.googleAccount), findsNothing);
    });
  }

  testWidgets('erase: as on first launch, with a new key', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = [const Locale('fr')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    FlutterSecureStorage.setMockInitialValues({});
    final folder = Directory.systemTemp.createTempSync('calpay_erase');
    addTearDown(() => folder.deleteSync(recursive: true));
    final data = File('${folder.path}/calpay.db');
    Future<AppDatabase> open({bool accounts = false}) => openAppDatabase(
      data,
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(const Locale('fr')),
        sampleAccounts: accounts,
      ),
    );
    late String? oldKey;
    await tester.runAsync(() async {
      final db = await open(accounts: true);
      final owner = OwnerRepository(db);
      await owner.link(owner1);
      await owner.setLanguage('en');
      await db.close();
      oldKey = await keyStorage.read(key: databaseKeyName);
    });

    // Encryption takes real time, in another isolate.
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsOneWidget);
      await settle(tester);
    }

    var left = 0;
    final reminded = <List<Reminder>>[];
    AppDatabase? db;
    await tester.pumpWidget(
      AppStart(
        open: () async => db = await open(),
        file: () async => data,
        google: (
          ask: () async => other,
          leave: () async => left++,
          online: () async => true,
        ),
        reminders: (
          replace: (all, _) async => reminded.add(all),
          ask: () async {},
          allowed: () async => true,
        ),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      var closed = false;
      unawaited(db?.close().then((_) => closed = true));
      for (var i = 0; i < 100 && !closed; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    });
    // There is no phone to ask here, so the lock is opened directly.
    await waitFor(find.text('Unlock'));
    ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(lockProvider.notifier).openUnprotected();
    await settle(tester);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    await tap(tester, find.text('Erase all data'));
    expect(find.textContaining('permanently erased'), findsOneWidget);
    await tap(tester, find.text('Keep my data'));
    expect(data.existsSync(), isTrue);

    await tap(tester, find.text('Erase all data'));
    await tester.tap(find.widgetWithText(FilledButton, 'Erase'));
    // In the phone's language again.
    await waitFor(find.text('Commencer'));
    expect(left, 1);
    expect(reminded.last, isEmpty); // no name of the erased data comes back
    expect(find.byType(SnackBar), findsNothing);
    final newKey = await tester.runAsync(
      () => keyStorage.read(key: databaseKeyName),
    );
    expect(newKey, isNotNull);
    expect(newKey, isNot(oldKey));
    await tap(tester, find.text('Commencer'));
    await waitFor(find.text('Vos comptes aujourd’hui'));
  });

  test('only a higher build number is an update', () {
    expect(newerThan('0.1.0 (19)', 'v0.1.0-20'), '0.1.0 (20)');
    expect(newerThan('0.1.0 (99)', 'v0.2.0-100'), '0.2.0 (100)');
    for (final tag in ['v0.1.0-19', 'v0.2.0-9', 'v0.1.0', '', 'v1-20-x']) {
      expect(newerThan('0.1.0 (19)', tag), isNull, reason: tag);
    }
  });

  testWidgets('a new version is offered, and only then', (tester) async {
    final app = await TestApp.start(tester);
    var tag = 'v0.1.0-1';
    var browser = false;
    var opened = 0;
    app.updates = (
      latest: () async => tag.isEmpty ? throw StateError('offline') : tag,
      download: () async {
        opened++;
        return browser;
      },
    );
    final link = find.text('Version 0.1.0 (9999) disponible');
    Future<void> openSettings() async {
      await app.open();
      await tester.tap(find.byIcon(Icons.lock_outline));
      await settle(tester);
      await tester.tap(find.byTooltip('Réglages'));
      await settle(tester);
      expect(find.text('Version $appVersion'), findsOneWidget);
    }

    for (tag in ['v0.1.0-1', '']) {
      await openSettings();
      expect(find.textContaining('disponible'), findsNothing);
    }
    tag = 'v0.1.0-9999';
    await openSettings();
    await tester.tap(link);
    await settle(tester);
    expect(find.textContaining('Vos données restent'), findsOneWidget);
    await tester.tap(find.text('Télécharger'));
    await settle(tester);
    expect(find.textContaining('Aucun navigateur'), findsOneWidget);
    browser = true;
    await tester.tap(find.text('Télécharger'));
    await settle(tester);
    expect(find.text('Télécharger'), findsNothing); // the panel is closed
    expect(opened, 2);
  });
}
