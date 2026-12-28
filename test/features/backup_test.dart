import 'dart:async';
import 'dart:io';

import 'package:calpay/app/app.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/backup/backup.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const password = 'motdepasse 2026';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true; // other files
  late Directory phone;
  late File saved; // what the owner keeps elsewhere
  late Future<String?> Function(MethodCall call) picker;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('calpay_backup_ui');
    addTearDown(() => root.deleteSync(recursive: true));
    phone = Directory('${root.path}/phone')..createSync();
    saved = File('${root.path}/saved.calpay');
    FlutterSecureStorage.setMockInitialValues({});
    picker = (_) async => throw StateError('not expected');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_file_dialog'),
          (call) => picker(call),
        );
  });

  File data() => File('${phone.path}/calpay.db');
  List<String> files() =>
      [for (final f in phone.listSync()) f.uri.pathSegments.last]..sort();

  Future<AppDatabase> openData({bool accounts = false}) => openAppDatabase(
    data(),
    onFirstOpen: (db) => addStarterData(
      db,
      lookupAppLocalizations(const Locale('fr')),
      sampleAccounts: accounts,
    ),
  );

  /// Encryption takes real time, in another isolate.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Android's file choice copies the file for the app.
  Future<String?> pickSaved(MethodCall call) async {
    expect(call.method, 'pickFile');
    final folder = Directory('${phone.parent.path}/cache/file_dialog-2');
    folder.createSync(recursive: true);
    return saved.copySync('${folder.path}/picked').path;
  }

  /// A backup of three sample accounts, then a phone without anything.
  Future<void> makeSaved(WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await openData(accounts: true);
      final file = await createBackup(
        db,
        phone,
        password: password,
        today: Day(2026, 12, 1),
      );
      await file.copy(saved.path);
      await cleanBackupFiles(phone);
      await db.close();
      await data().delete();
    });
    FlutterSecureStorage.setMockInitialValues({});
  }

  Future<void> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = [const Locale('fr')];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    AppDatabase? db;
    await tester.pumpWidget(
      AppStart(
        open: () async => db = await openData(),
        file: () async => data(),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      // Opened by the app in the test's own time, so closed in it too.
      var closed = false;
      unawaited(db?.close().then((_) => closed = true));
      for (var i = 0; i < 100 && !closed && db != null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    });
  }

  final locked = find.byIcon(Icons.lock_outline);

  testWidgets('first launch: a backup replaces the first questions', (
    tester,
  ) async {
    await makeSaved(tester);
    await tester.runAsync(() async {
      final db = await openData();
      await OwnerRepository(db).link((id: 'google-new', email: null));
      await db.close();
    });
    await startApp(tester);
    await waitFor(tester, find.text('Commencer'));
    await tap(tester, find.text('Commencer'));

    Directory(
      '${phone.parent.path}/cache/file_dialog-1',
    ).createSync(recursive: true);
    picker = pickSaved;
    await tap(tester, find.text('Restaurer une sauvegarde'));
    await waitFor(tester, find.text('Restaurer cette sauvegarde ?'));
    expect(find.textContaining('remplacera'), findsNothing);

    // A mistake in the password changes nothing, and can be corrected.
    await tester.enterText(find.byType(TextField).last, 'motdepasse 2025');
    await tap(tester, find.text('Restaurer'));
    await waitFor(tester, find.textContaining('Mot de passe incorrect'));
    await tester.enterText(find.byType(TextField).last, password);
    await tap(tester, find.text('Restaurer'));

    await waitFor(tester, locked);
    expect(find.text('Sauvegarde restaurée.'), findsOneWidget);
    expect(find.text('Espèces'), findsWidgets);
    expect(files(), ['calpay.db']);
    // Also gone: the copy of an earlier restore, stopped halfway.
    expect(Directory('${phone.parent.path}/cache').listSync(), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      final db = await openData();
      expect((await OwnerRepository(db).google())?.id, 'google-new');
      await db.close();
    });
  });

  testWidgets('a lost key: the restore gives the data back', (tester) async {
    await makeSaved(tester);
    await tester.runAsync(() async => (await openData()).close());
    FlutterSecureStorage.setMockInitialValues({});
    await startApp(tester);
    await waitFor(tester, find.textContaining('ne peuvent pas être ouvertes'));

    picker = pickSaved;
    await tap(tester, find.text('Restaurer un fichier'));
    await waitFor(tester, find.textContaining('remplacera'));
    await tester.enterText(find.byType(TextField), password);
    await tap(tester, find.text('Restaurer'));
    await waitFor(tester, locked);
    expect(files(), ['calpay.db']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  group('settings:', () {
    /// On the settings page. [folder] is where working files go.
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
        dataFile: data(),
      );
      await tap(tester, find.byIcon(Icons.tune_rounded));
      return app;
    }

    Future<void> fill(WidgetTester tester, String a, String b) async {
      await tester.enterText(find.byType(TextField).first, a);
      await tester.enterText(find.byType(TextField).last, b);
      await settle(tester);
    }

    testWidgets('the eye shows and hides one password', (tester) async {
      final handle = tester.ensureSemantics();
      await settings(tester);
      await tap(tester, find.text('Créer une sauvegarde'));
      await fill(tester, password, password);
      List<bool> hidden() => [
        for (final f in tester.widgetList<TextField>(find.byType(TextField)))
          f.obscureText,
      ];
      expect(hidden(), [true, true]);
      // The field keeps its label, and the eye is an item of its own.
      expect(
        tester.getSemantics(find.byType(EditableText).first),
        isSemantics(
          label: 'Mot de passe du fichier, 10 caractères minimum',
          isTextField: true,
          isObscured: true,
        ),
      );
      final eye = find.byTooltip('Afficher le mot de passe').first;
      expect(
        tester.getSemantics(eye),
        isSemantics(isButton: true, isTextField: false, hasTapAction: true),
      );

      await tap(tester, eye);
      expect(hidden(), [false, true]);
      expect(find.text(password), findsNWidgets(2)); // nothing typed is lost
      await tap(tester, find.byTooltip('Masquer le mot de passe'));
      expect(hidden(), [true, true]);
      handle.dispose();
    });

    // The engine needs an encrypted database, which TestApp does not have:
    // here the copy fails, and what matters is what the owner sees.
    testWidgets('two equal passwords of 10 characters are needed', (
      tester,
    ) async {
      await settings(tester);
      expect(find.textContaining('Aucune sauvegarde'), findsOneWidget);
      await tap(tester, find.text('Créer une sauvegarde'));
      final save = find.widgetWithText(FilledButton, 'Choisir où enregistrer');
      bool ready() => tester.widget<FilledButton>(save).onPressed != null;

      await fill(tester, 'court', 'court');
      expect(ready(), isFalse);
      expect(find.textContaining('ne peut pas être récupéré'), findsOneWidget);
      await fill(tester, password, 'motdepasse 2025');
      expect(ready(), isFalse);
      expect(find.textContaining('sont différents'), findsOneWidget);
      await fill(tester, password, password);
      expect(ready(), isTrue);

      await tap(tester, save);
      await waitFor(tester, find.textContaining('La sauvegarde a échoué'));
      expect(ready(), isTrue);
      expect(files(), isEmpty);
    });

    testWidgets('an hour in the file picker does not lock the app', (
      tester,
    ) async {
      final app = await settings(tester);
      final answer = Completer<String?>();
      picker = (_) => answer.future;
      await tap(tester, find.text('Restaurer un fichier'));
      // Android can answer before the app is visible again.
      await app.leaveFor(
        const Duration(hours: 1),
        beforeReturn: () async {
          answer.complete(null);
          await tester.idle();
        },
      );
      expect(locked, findsNothing);
      expect(find.text('Restaurer un fichier'), findsOneWidget);

      await app.leaveFor(const Duration(minutes: 2));
      expect(locked, findsOneWidget);
    });

    for (final language in ['fr', 'en']) {
      testWidgets('small screen and large text: $language', (tester) async {
        await settings(
          tester,
          language: language,
          textScale: 2,
          size: const Size(320, 568),
        );
        final t = lookupAppLocalizations(Locale(language));
        await tap(tester, find.text(t.createBackup));
        await tap(tester, find.text(t.cancel));
        saved.writeAsStringSync('not a backup');
        picker = pickSaved;
        await tap(tester, find.text(t.restoreFile));
        await waitFor(tester, find.text(t.restoreTitle));
        expect(tester.takeException(), isNull);
        await tap(tester, find.text(t.cancel));
        expect(find.text(t.restoreTitle), findsNothing);
      });
    }
  });

  testWidgets('a reminder after 30 days without a backup', (tester) async {
    final app = await TestApp.start(tester); // accounts created on 25 December
    final link = find.text('Créer une sauvegarde');
    Future<void> on(DateTime day) async {
      app.now = day;
      await app.open();
      await tester.tap(locked);
      await settle(tester);
    }

    expect(link, findsNothing);
    await on(DateTime(2027, 1, 24, 12));
    expect(link, findsNothing);
    await on(DateTime(2027, 1, 25, 12));
    expect(link, findsOneWidget);
    expect(find.textContaining('Aucune sauvegarde'), findsOneWidget);

    await app.run(
      () => OwnerRepository(app.db).rememberBackup(Day(2027, 1, 24)),
    );
    await settle(tester);
    expect(link, findsNothing);
    await on(DateTime(2027, 2, 24, 12));
    expect(find.textContaining('il y a 31 jours'), findsOneWidget);
    await tap(tester, link);
    expect(find.text('Restaurer un fichier'), findsOneWidget);
  });
}
