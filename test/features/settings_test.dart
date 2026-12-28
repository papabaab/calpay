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
import 'package:calpay/features/settings/settings_page.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final locked = find.byIcon(Icons.lock_outline);
  final signIn = find.text('Continuer avec Google');
  final signOutLink = find.text('Se déconnecter, sans effacer les données');
  final signOut = find.widgetWithText(FilledButton, 'Se déconnecter');
  final backUp = find.text('Créer une sauvegarde');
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

  testWidgets('sign-out: closed until the same account comes back, locked', (
    tester,
  ) async {
    final app = await settings(tester);
    expect(find.text('owner@example.com'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);
    await tap(tester, signOutLink);
    expect(find.textContaining('demandera Internet'), findsOneWidget);
    expect(find.textContaining('owner@example.com'), findsWidgets);
    expect(find.textContaining('hors ligne'), findsNothing);
    await tap(tester, find.text('Rester connecté'));
    expect(signOut, findsNothing);

    await tap(tester, signOutLink);
    await tap(tester, signOut);
    expect(app.leftGoogle, 1);
    expect(find.textContaining('Vous êtes déconnecté'), findsOneWidget);
    expect(find.textContaining('owner@example.com'), findsNothing);

    await app.open(); // stopped and started again: still closed
    expect(signIn, findsOneWidget);
    expect(locked, findsNothing);
    app.google = SignInProblem.offline;
    await tap(tester, signIn);
    expect(find.textContaining('Pas d’accès à Internet'), findsOneWidget);

    app.google = owner1;
    await tap(tester, find.text('Réessayer'));
    expect(locked, findsOneWidget);
    expect(find.text('Espèces'), findsWidgets);
  });

  testWidgets('sign-out then back at once: the fingerprint is still asked', (
    tester,
  ) async {
    await settings(tester);
    await tap(tester, signOutLink);
    await tap(tester, signOut);
    await tap(tester, signIn);
    expect(locked, findsOneWidget);
    expect(find.text('Cashflow'), findsNothing);
  });

  testWidgets('offline: a clearer warning, and Google cannot stop it', (
    tester,
  ) async {
    final app = await settings(tester);
    app
      ..online = false
      ..leaveGoogle = () => Completer<void>().future; // never answers
    await tap(tester, signOutLink);
    expect(find.textContaining('Vous êtes hors ligne'), findsOneWidget);
    await tester.tap(signOut);
    await tester.pump();
    expect(find.text('Déconnexion…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(find.textContaining('Vous êtes déconnecté'), findsOneWidget);

    app.leaveGoogle = () => throw StateError('Google is broken');
    await tap(tester, signIn);
    await tap(tester, locked);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    await tap(tester, signOutLink);
    await tap(tester, signOut);
    expect(find.textContaining('Vous êtes déconnecté'), findsOneWidget);
  });

  testWidgets('another account: refused, and the data stays out of reach', (
    tester,
  ) async {
    final app = await settings(tester);
    // Overdue, but nothing may leave once signed out.
    FlutterSecureStorage.setMockInitialValues({
      'auto_backup':
          '{"every":1,"last":"2026-12-01","sent":[],"password":"secret"}',
    });
    var online = 0;
    app
      ..dataFile = File('nowhere/calpay.db')
      ..onOnline = () => online++;
    await tap(tester, signOutLink);
    await tap(tester, signOut);
    app.google = other;
    await tap(tester, signIn);
    online = 0;
    expect(find.textContaining('un autre compte Google'), findsOneWidget);
    expect(find.textContaining('owner@example.com'), findsNothing);
    expect(app.leftGoogle, 2); // the refused account does not stay
    expect(await app.run(OwnerRepository(app.db).google), owner1);

    // Not without the owner's fingerprint.
    app.phoneAnswer = UnlockResult.refused;
    await tap(tester, find.text('Sauvegarder puis effacer'));
    expect(backUp, findsNothing);
    expect(eraseAll, findsNothing);
    app.phoneAnswer = UnlockResult.unlocked;
    await tap(tester, find.text('Sauvegarder puis effacer'));
    expect(backUp, findsOneWidget);
    expect(eraseAll, findsOneWidget);
    expect(online, 0); // the first thing a sending asks
    // It would give the data to the old account again.
    expect(find.text('Restaurer un fichier'), findsNothing);

    // The panel goes too, or anyone could then erase without a fingerprint.
    await tap(tester, eraseAll);
    expect(find.text('Garder mes données'), findsOneWidget);
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.text('Garder mes données'), findsNothing);
    expect(backUp, findsNothing);
    expect(find.text('Sauvegarder puis effacer'), findsOneWidget);
    await tap(tester, find.text('Sauvegarder puis effacer'));
    await tap(tester, find.byIcon(Icons.chevron_left_rounded));
    expect(backUp, findsNothing);

    // Going back has locked the app again.
    app.google = owner1;
    await tap(tester, find.text('Choisir un autre compte'));
    expect(locked, findsOneWidget);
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
      final app = await settings(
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
      app.online = false;
      await tap(tester, find.text(t.signOutKeepData));
      await tap(tester, find.widgetWithText(FilledButton, t.signOut));
      app.google = other;
      await tap(tester, find.text(t.continueWithGoogle));
      await tap(tester, find.text(t.backUpThenErase));
      expect(find.text(t.changeAccount), findsOneWidget);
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
      await owner.signOut();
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
    // Signed out, in the language of the data; another account is refused.
    await waitFor(find.textContaining('You are signed out'));
    await tap(tester, find.text('Continue with Google'));
    expect(find.text('Back up, then erase'), findsOneWidget);
    // There is no phone to ask here, so the lock is opened directly.
    ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(lockProvider.notifier).openUnprotected();
    await settle(tester);
    await tap(tester, find.text('Erase all data'));
    expect(find.textContaining('permanently erased'), findsOneWidget);
    await tap(tester, find.text('Keep my data'));
    expect(data.existsSync(), isTrue);

    await tap(tester, find.text('Erase all data'));
    await tester.tap(find.widgetWithText(FilledButton, 'Erase'));
    // In the phone's language again.
    await waitFor(signIn);
    expect(left, 2);
    expect(reminded.last, isEmpty); // no name of the erased data comes back
    expect(find.textContaining('Vous êtes déconnecté'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    final newKey = await tester.runAsync(
      () => keyStorage.read(key: databaseKeyName),
    );
    expect(newKey, isNotNull);
    expect(newKey, isNot(oldKey));
    await tap(tester, signIn); // the account refused before
    await waitFor(find.text('Vos comptes aujourd’hui'));
  });
}
