import 'dart:async';
import 'dart:convert';

import 'package:calpay/app/app.dart';
import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/receipt_repository.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/receipts/queue.dart';
import 'package:calpay/features/receipts/photo.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

void main() {
  final photo = img.encodeJpg(img.Image(width: 40, height: 60));
  final answer = jsonEncode({
    'isReceipt': true,
    'merchant': 'Auchan Mermoz',
    'date': '2026-12-24',
    'currency': 'XOF',
    'total': '11400',
    'category': 'Alimentation',
    'items': <Object>[],
  });
  final save = find.widgetWithText(FilledButton, 'Enregistrer la dépense');
  const short = Duration(seconds: 5);
  const long = Duration(minutes: 2);

  Future<TestApp> start(
    WidgetTester tester, {
    Object ai = AiProblem.offline,
    int waiting = 1,
    bool agreed = true,
    String language = 'fr',
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    final app = await TestApp.start(
      tester,
      unlocked: false,
      language: language,
      textScale: textScale,
      size: size,
    );
    app.aiAnswer = ai;
    // One at a time: the screen reads again after each change.
    await app.run(() => OwnerRepository(app.db).setAi(agreed));
    await settle(tester);
    for (var i = 0; i < waiting; i++) {
      await app.run(() => ReceiptRepository(app.db).add(photo));
      await settle(tester);
    }
    return app;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> unlock(WidgetTester tester) =>
      tap(tester, find.byIcon(Icons.lock_outline));

  Future<List<Receipt>> receipts(TestApp app) =>
      app.run(() => app.db.select(app.db.receipts).get());

  Future<Receipt> only(TestApp app) async => (await receipts(app)).single;

  Future<Entry> entry(TestApp app) async =>
      (await app.run(() => app.db.select(app.db.entries).get())).single;

  ReceiptQueue queue(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(CalpayApp)),
  ).read(receiptQueueProvider.notifier);

  /// An expense tied to the receipt, as when it is typed while offline.
  Future<String> type(TestApp app, {int amount = 700}) => app.run(
    () async => EntryRepository(app.db).save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: (await app.db.select(app.db.accounts).get()).first.id,
        amount: amount,
        occurredOn: Day.of(app.now),
        note: 'Avec Awa',
      ),
      receiptId: (await app.db.select(app.db.receipts).get()).single.id,
      receiptDone: false,
    ),
  );

  testWidgets('typed offline, then read: the same expense is updated', (
    tester,
  ) async {
    final app = await start(tester);
    await unlock(tester);
    await tap(tester, find.text('1 reçu à traiter'));
    expect(find.text('En attente de lecture'), findsOneWidget);
    expect(find.text('Pas de connexion à Internet.'), findsOneWidget);
    await tap(tester, find.text('En attente de lecture'));
    expect(find.textContaining('Le reçu est gardé'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '700');
    await settle(tester);
    await tap(tester, save);
    final typed = await entry(app);
    expect((typed.amount, typed.source), (700, EntrySource.receipt));
    final kept = await only(app);
    expect(
      (kept.status, kept.entryId, kept.attempts),
      (ReceiptStatus.queued, typed.id, 0),
    );

    // Stopped, then opened again with a connection.
    app.aiAnswer = answer;
    await app.open();
    await unlock(tester);
    expect((await only(app)).status, ReceiptStatus.ready);
    await tap(tester, find.text('1 reçu à traiter'));
    expect(find.text('À vérifier'), findsOneWidget);
    expect(figureIn('700 FCFA déjà saisis'), findsOneWidget);
    await tap(tester, find.text('À vérifier'));
    expect(figureIn('Vous aviez saisi 700 FCFA'), findsOneWidget);
    expect((await entry(app)).amount, 700); // not before the owner agrees
    await tap(tester, save);
    final updated = await entry(app);
    expect(
      (updated.id, updated.amount, updated.occurredOn, updated.merchant),
      (typed.id, 11400, '2026-12-24', 'Auchan Mermoz'),
    );
    final done = await only(app);
    expect((done.status, done.entryId), (ReceiptStatus.applied, typed.id));
    expect(find.text('Aucun reçu à traiter.'), findsOneWidget);
  });

  testWidgets('a receipt never gives two expenses', (tester) async {
    final app = await start(tester);
    // Nobody says that there is one already.
    final ids = {await type(app), await type(app, amount: 900)};
    expect(ids, hasLength(1));
    expect((await entry(app)).amount, 900);
  });

  testWidgets('what the owner entered can be kept as it is', (tester) async {
    final app = await start(tester, ai: answer);
    final id = await type(app);
    await unlock(tester);
    await tap(tester, find.text('1 reçu à traiter'));
    await tap(tester, find.text('À vérifier'));
    expect(find.text('Avec Awa'), findsOneWidget);
    await tap(tester, find.text('Garder ma saisie'));
    final e = await entry(app);
    expect((e.id, e.amount, e.occurredOn), (id, 700, '2026-12-25'));
    expect((await only(app)).status, ReceiptStatus.applied);
  });

  testWidgets('no connection and no quota are not attempts, failures are', (
    tester,
  ) async {
    final app = await start(tester);
    await unlock(tester);
    for (final problem in [AiProblem.offline, AiProblem.quota]) {
      app.aiAnswer = problem;
      for (var i = 0; i < 4; i++) {
        await app.leaveFor(short);
      }
    }
    expect(app.sentToAi, hasLength(9));
    expect(
      ((await only(app)).status, (await only(app)).attempts),
      (ReceiptStatus.queued, 0),
    );

    app.aiAnswer = AiProblem.unavailable;
    for (final (attempts, status) in [
      (1, ReceiptStatus.queued),
      (2, ReceiptStatus.queued),
      (3, ReceiptStatus.failed),
      (3, ReceiptStatus.failed), // left alone from then on
    ]) {
      await app.leaveFor(short);
      final r = await only(app);
      expect((r.attempts, r.status), (attempts, status));
    }
    expect(app.sentToAi, hasLength(12));

    await tap(tester, find.text('1 reçu à traiter'));
    expect(find.text('Non lu'), findsOneWidget);
    app.aiAnswer = answer;
    await tap(tester, find.text('Réessayer'));
    expect(find.text('À vérifier'), findsOneWidget);
  });

  testWidgets('the fingerprint panel does not count a failure twice', (
    tester,
  ) async {
    final app = await start(tester, ai: AiProblem.unavailable, waiting: 2);
    final late = Completer<void>();
    app.beforeAiAnswer = () => late.future;
    // The panel closes just after the unlock: the app comes back to the front
    // while the first receipt is being read.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await unlock(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    late.complete();
    await settle(tester);
    expect(app.sentToAi, hasLength(1));
    expect(
      (await receipts(app)).map((r) => r.attempts),
      unorderedEquals([1, 0]),
    );
  });

  testWidgets('one failure of Google does not use up the others', (
    tester,
  ) async {
    final app = await start(tester, ai: AiProblem.unavailable, waiting: 3);
    await unlock(tester);
    expect(app.sentToAi, hasLength(1));
    // An unreadable photo says nothing about the next ones.
    app.aiAnswer = '{"isReceipt": false}';
    await app.leaveFor(short);
    expect(app.sentToAi, hasLength(4));
    expect(
      (await receipts(app)).map((r) => r.status),
      everyElement(ReceiptStatus.failed),
    );
  });

  testWidgets('the connection is tried again after a minute', (tester) async {
    final app = await start(tester);
    await unlock(tester);
    app.aiAnswer = answer;
    await tester.pump(const Duration(seconds: 50));
    await settle(tester);
    expect(app.sentToAi, hasLength(1));
    await tester.pump(const Duration(seconds: 15));
    await settle(tester);
    expect((await only(app)).status, ReceiptStatus.ready);
  });

  testWidgets('nothing is sent while locked, hidden or without agreement', (
    tester,
  ) async {
    final app = await start(tester, ai: answer, waiting: 2, agreed: false);
    app.log.reads.clear();
    await tester.runAsync(queue(tester).run);
    await settle(tester);
    expect(app.sentToAi, isEmpty);
    expect(app.log.reads.where((q) => q.contains('receipts')), isEmpty);

    await unlock(tester);
    expect(app.sentToAi, isEmpty); // AI is off
    expect((await receipts(app)).first.attempts, 0);
    await app.run(() => OwnerRepository(app.db).setAi(true));

    // Out of sight for long: only the return closes the lock.
    await app.leaveFor(
      long,
      beforeReturn: () async {
        unawaited(queue(tester).run());
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.idle();
        }
        expect(app.sentToAi, isEmpty);
      },
    );
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    await tester.pump(long);
    await settle(tester);
    expect(app.sentToAi, isEmpty);

    // Hidden during the first one: the second waits.
    final first = Completer<void>();
    app.beforeAiAnswer = () => first.future;
    await unlock(tester);
    expect(app.sentToAi, hasLength(1));
    await app.leaveFor(
      long,
      beforeReturn: () async {
        first.complete();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.idle();
      },
    );
    expect(app.sentToAi, hasLength(1));
    expect(
      (await receipts(app)).map((r) => r.status),
      unorderedEquals([ReceiptStatus.ready, ReceiptStatus.queued]),
    );
  });

  testWidgets('what is erased meanwhile does not come back', (tester) async {
    final app = await start(tester, ai: answer);
    var late = Completer<void>();
    app.beforeAiAnswer = () => late.future;
    await unlock(tester);
    final repository = ReceiptRepository(app.db);
    final id = (await only(app)).id;
    await app.run(() => repository.erase(id));
    late.complete();
    await settle(tester);
    final erased = await only(app);
    expect((erased.attempts, erased.status), (0, ReceiptStatus.queued));
    expect(
      (erased.image, erased.draftJson, erased.entryId),
      (null, null, null),
    );
    expect(find.text('1 reçu à traiter'), findsNothing);
    final refused = await app.run(() async {
      try {
        await EntryRepository(app.db).save(
          EntryDraft(
            kind: EntryKind.expense,
            accountId: (await app.db.select(app.db.accounts).get()).first.id,
            amount: 1,
            occurredOn: Day.of(app.now),
          ),
          receiptId: id,
        );
        return false;
      } on EntryRejected {
        return true;
      }
    });
    expect(refused, isTrue);
    expect(await app.savedEntries(), 0);
  });

  testWidgets(
    'a deleted expense takes its receipt out, undoing brings it back',
    (tester) async {
      final app = await start(tester);
      final id = await type(app);
      final entries = EntryRepository(app.db);
      await unlock(tester);
      expect(find.text('1 reçu à traiter'), findsOneWidget);
      await app.run(() => entries.delete(id));
      await settle(tester);
      expect(find.text('1 reçu à traiter'), findsNothing);
      final sent = app.sentToAi.length;
      await app.leaveFor(short);
      expect(app.sentToAi, hasLength(sent));
      await app.run(() => entries.restore(id));
      await settle(tester);
      expect(find.text('1 reçu à traiter'), findsOneWidget);
    },
  );

  testWidgets('a receipt is deleted after a question', (tester) async {
    final app = await start(tester, ai: '{"isReceipt": false}');
    await unlock(tester);
    await tap(tester, find.text('1 reçu à traiter'));
    await tap(tester, find.text('Non lu'));
    expect(find.textContaining('pas pu lire ce reçu'), findsOneWidget);
    await tap(tester, find.text('Supprimer ce reçu'));
    expect(find.textContaining('aucune dépense'), findsOneWidget);
    await tap(tester, find.text('Annuler'));
    expect((await only(app)).image, isNotNull);
    await tap(tester, find.text('Supprimer ce reçu'));
    await tap(tester, find.widgetWithText(FilledButton, 'Supprimer ce reçu'));
    expect((await only(app)).image, isNull);
    expect(find.text('Aucun reçu à traiter.'), findsOneWidget);
  });

  for (final language in ['fr', 'en']) {
    testWidgets('fits a small phone with large text: $language', (
      tester,
    ) async {
      final app = await start(
        tester,
        ai: AiProblem.quota,
        language: language,
        textScale: 2,
        size: const Size(320, 640),
      );
      await type(app);
      final t = lookupAppLocalizations(Locale(language));
      await unlock(tester);
      await tap(tester, find.text(t.openReceipts(1)));
      expect(find.text(t.aiQuota), findsOneWidget);
      await tap(tester, find.text(t.receiptQueued));
      expect(find.text(t.receiptKept), findsOneWidget);
      app.aiAnswer = answer;
      await tap(tester, find.text(t.retry));
      expect(find.text(t.receiptIntro), findsOneWidget);
      expect(find.byType(ReceiptPhoto), findsOneWidget);
      await tap(tester, find.text(t.eraseReceipt));
      expect(find.text(t.erasePhotoBody), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
