import 'dart:io';
import 'dart:typed_data';

import 'package:calpay/app/app.dart';
import 'package:calpay/app/widgets.dart' show amountsShownProvider;
import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/providers.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/features/access/lock.dart';
import 'package:calpay/features/access/setup.dart';
import 'package:calpay/features/backup/auto.dart';
import 'package:calpay/features/backup/drive.dart';
import 'package:calpay/features/backup/backup_section.dart';
import 'package:calpay/features/plan/reminders.dart';
import 'package:calpay/features/settings/update.dart';
import 'package:calpay/features/receipts/photo.dart';
import 'package:calpay/features/settings/language.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:drift/drift.dart'
    show DatabaseConnection, QueryExecutor, QueryInterceptor, ApplyInterceptor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

/// Lets the database answer, then finishes the animations.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

/// Lists the SQL that reads data, to check what the locked app can see.
class ReadLog extends QueryInterceptor {
  final reads = <String>[];

  /// Reads wait for it, as on a slow phone.
  Future<void>? hold;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    reads.add(statement);
    if (hold case final hold?) await hold;
    return executor.runSelect(statement, args);
  }
}

const GoogleAccount owner1 = (id: 'google-1', email: 'owner@example.com');

/// The real app on a database in memory, with three sample accounts.
class TestApp {
  TestApp._(this.tester, this.db, this.log);
  final WidgetTester tester;
  final AppDatabase db;
  final ReadLog log;

  DateTime now = DateTime(2026, 12, 25, 12);
  UnlockResult phoneAnswer = UnlockResult.unlocked;

  /// What Google answers: an account, or a problem to throw.
  Object google = owner1;
  int askedGoogle = 0;
  int leftGoogle = 0;
  bool online = true;
  void Function() onOnline = () {};

  /// What GitHub says of the last release. Null: the phone cannot update so.
  Updates? updates;

  /// Neither AI nor Drive there for now.
  bool iphone = false;

  /// The app hides them at first: most tests read them.
  bool amountsShown = true;

  /// How Google answers a sign-out.
  Future<void> Function() leaveGoogle = () async {};

  /// What the phone would show, and how often its permission was asked.
  List<Reminder> reminders = [];
  int askedToRemind = 0;
  bool mayRemind = true;

  /// How Google Drive answers. Not expected unless a test says so.
  Drive drive = (
    allow: (_) async => throw StateError('not expected'),
    send: (_, _, _) async => throw StateError('not expected'),
    discard: (_, _) async => throw StateError('not expected'),
  );

  /// What was sent to the AI, and what it answers: a text, or a problem.
  final sentToAi = <AiRequest>[];
  Object aiAnswer = '[]';

  /// Runs before the answer comes.
  Future<void> Function() beforeAiAnswer = () async {};

  /// What the camera or the photo gallery gives. Null: nothing was chosen.
  Future<Uint8List?> Function(ImageSource from) pickPhoto = (_) async => null;

  /// Where a backup or a restore would work. The data itself is in memory.
  File? dataFile;

  static Future<TestApp> start(
    WidgetTester tester, {
    bool unlocked = true,
    bool signedIn = true,
    bool accounts = true,
    bool archived = false,
    String language = 'fr',
    double textScale = 1,
    Size size = const Size(390, 844),
    File? dataFile,
    bool amountsShown = true,
    bool iphone = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final log = ReadLog();
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory().interceptWith(log),
        closeStreamsSynchronously: true,
      ),
      onFirstOpen: (db) => addStarterData(
        db,
        lookupAppLocalizations(Locale(language)),
        sampleAccounts: accounts,
        now: DateTime(2026, 12, 25, 12),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox()); // stop listening first
      await tester.runAsync(db.close);
    });
    // Database work needs real time, which widget tests normally freeze.
    final app = TestApp._(tester, db, log)
      ..dataFile = dataFile
      ..amountsShown = amountsShown
      ..iphone = iphone;
    if (signedIn) await app.run(() => OwnerRepository(db).link(owner1));
    if (archived) {
      await app.run(
        () => db.customStatement('UPDATE accounts SET archived = 1'),
      );
    }
    await app.open();
    if (unlocked) {
      await tester.tap(find.byIcon(Icons.lock_outline));
      await settle(tester);
    }
    return app;
  }

  /// Starts the app again on the same data.
  Future<void> open() async {
    await tester.pumpWidget(const SizedBox());
    final step = await run(() => OwnerRepository(db).nextStep());
    final language = await tester.runAsync(OwnerRepository(db).language);
    final lockDelay = await tester.runAsync(OwnerRepository(db).lockDelay);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(db),
          if (amountsShown)
            amountsShownProvider.overrideWithBuild((_, _) => true),
          if (iphone) ...[
            aiAvailableProvider.overrideWithValue(false),
            driveAvailableProvider.overrideWithValue(false),
          ],
          setupAtStartProvider.overrideWithValue(step),
          languageAtStartProvider.overrideWithValue(language),
          lockDelayAtStartProvider.overrideWithValue(lockDelay),
          googleProvider.overrideWithValue((
            ask: () async {
              askedGoogle++;
              final answer = google;
              return answer is GoogleAccount ? answer : throw answer;
            },
            leave: () {
              leftGoogle++;
              return leaveGoogle();
            },
            online: () async {
              onOnline();
              return online;
            },
          )),
          driveProvider.overrideWith((_) => drive),
          updatesProvider.overrideWith((_) => updates),
          remindersProvider.overrideWithValue((
            replace: (all, _) async => reminders = all,
            ask: () async {
              askedToRemind++;
              reminders = []; // an iPhone drops what came before its yes
            },
            allowed: () async => mayRemind,
          )),
          aiSendProvider.overrideWithValue((request) async {
            sentToAi.add(request);
            await beforeAiAnswer();
            final answer = aiAnswer;
            return answer is String ? answer : throw answer;
          }),
          pickPhotoProvider.overrideWithValue((from) => pickPhoto(from)),
          clockProvider.overrideWithValue(() => now),
          dataFileProvider.overrideWithValue(() async => dataFile!),
          putInPlaceProvider.overrideWithValue((_) async {}),
          phoneUnlockProvider.overrideWithValue((_) async => phoneAnswer),
        ],
        child: const CalpayApp(),
      ),
    );
    await settle(tester);
  }

  /// Runs a database query outside the frozen time of widget tests.
  Future<T> run<T>(Future<T> Function() query) async =>
      (await tester.runAsync(query)) as T;

  Future<int> savedEntries() async =>
      (await run(() => db.select(db.entries).get())).length;

  /// Leaves the app for [time], then comes back.
  Future<void> leaveFor(
    Duration time, {
    Future<void> Function()? beforeReturn,
    bool settled = true,
  }) async {
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    for (final s in away) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(time);
    await beforeReturn?.call();
    for (final s in [...away.reversed.skip(1), AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    if (settled) await settle(tester);
  }
}

/// Amounts are shown with spaces that never break across lines.
Finder figure(String text) => find.text(text.replaceAll(' ', '\u00a0'));

/// The same inside a sentence, whatever its spaces.
Finder figureIn(String text) => find.textContaining(
  RegExp(RegExp.escape(text).replaceAll(' ', '[ \u00a0]')),
);
