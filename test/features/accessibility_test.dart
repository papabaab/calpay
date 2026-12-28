import 'dart:io';

import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/receipt_repository.dart';
import 'package:calpay/core/data/recurring_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/entries/review_page.dart';
import 'package:calpay/features/receipts/photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

/// Task032: every address of the app, filled, in both languages.
void main() {
  final today = Day(2026, 12, 25);
  final photo = img.encodeJpg(img.Image(width: 60, height: 120));

  /// One of everything. Returns the addresses to visit.
  Future<List<(String, Object?)>> fill(TestApp app) => app.run(() async {
    final db = app.db;
    DateTime clock() => app.now;
    await db.customStatement("UPDATE accounts SET opened_on = '2026-10-01'");
    await OwnerRepository(db).setAi(true);
    final entries = EntryRepository(db, clock: clock);
    final accounts = await entries.watchAccountNames().first;
    final food = (await entries.watchExpenseCategoryNames().first).first.id;
    await entries.save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: accounts.first.id,
        amount: 27500,
        occurredOn: today,
        splits: [(categoryId: food, amount: 27500)],
        merchant: 'Boutique du coin',
        note: 'Pour la semaine',
      ),
    );
    final entry = (await db.select(db.entries).get()).single.id;
    await BudgetRepository(db, clock: clock).set(food, 25000);
    final goals = GoalRepository(db, clock: clock);
    await goals.save(
      name: 'Ordinateur',
      target: 400000,
      date: Day(2027, 3, 31),
    );
    final goal = (await goals.watchAll().first).single.id;
    await goals.move(goal, 100000);
    await RecurringRepository(db, entries, clock: clock).save(
      RuleDraft(
        kind: EntryKind.expense,
        label: 'Loyer',
        accountId: accounts.first.id,
        amount: 150000,
        frequency: Frequency.monthly,
        next: today,
      ),
    );
    final rule = (await db.select(db.recurringRules).get()).single.id;
    final receipt = await ReceiptRepository(db).add(photo);
    final Review review = (
      source: EntrySource.quickList,
      text: 'Midi 2500, taxi',
      proposals: [
        (
          kind: EntryKind.expense,
          label: 'Midi',
          amount: 2500,
          day: today,
          categoryId: food,
          accountId: accounts.first.id,
        ),
        (
          kind: null,
          label: 'Taxi',
          amount: null,
          day: null,
          categoryId: null,
          accountId: null,
        ),
      ],
    );
    final PagePhoto pagePhoto = (jpeg: photo);
    return [
      ('/cashflow', null),
      ('/accounts', null),
      ('/plan', null),
      ('/assistant', null),
      ('/assistant?list', null),
      ('/add', null),
      ('/add?kind=transfer', null),
      ('/entry?id=$entry', null),
      ('/recurring', null),
      ('/recurring?id=$rule', null),
      ('/goal', null),
      ('/goal?id=$goal', null),
      ('/entries?kind=month&day=2026-12-01', null),
      ('/account', null),
      ('/account?id=${accounts.first.id}', null),
      ('/review', review),
      ('/crop', pagePhoto),
      ('/receipt?id=$receipt', null),
      ('/receipts', null),
      ('/ai', null),
      ('/settings', null),
      ('/categories', null),
    ];
  });

  for (final language in ['fr', 'en']) {
    for (final large in [false, true]) {
      testWidgets('every screen: $language, ${large ? 'large' : 'normal'}', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final app = await TestApp.start(
          tester,
          language: language,
          textScale: large ? 2 : 1,
          // Tall enough to show the whole page, or as small as phones get.
          size: large ? const Size(320, 640) : const Size(390, 2400),
        );
        await tester.pumpWidget(const SizedBox());
        final pages = await fill(app);
        final problems = <String>[];
        Future<void> check(String page) async {
          final error = tester.takeException();
          if (error != null) {
            problems.add('$page: ${'$error'.split('\n').first}');
          }
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          )) {
            final text = p.text.toPlainText();
            // The examples inside empty fields may be cut on the smallest phone.
            if (p.didExceedMaxLines && !text.contains(RegExp('ex[ae]mple'))) {
              problems.add('$page, cut: $text');
            }
          }
          for (final (name, rule) in [
            ('label', labeledTapTargetGuideline),
            ('size', androidTapTargetGuideline),
            // Measured on the drawn letters. Linux, so GitHub, draws them
            // thinner and finds good colours too pale: checked on the Mac.
            if (!large && !Platform.isLinux)
              ('contrast', textContrastGuideline),
          ]) {
            final result = await rule.evaluate(tester);
            if (!result.passed) problems.add('$page, $name: ${result.reason}');
          }
        }

        // On, late and refused: all there is to show.
        FlutterSecureStorage.setMockInitialValues({
          'auto_backup':
              '{"every":7,"last":"2026-12-01","sent":[],"password":"x"}',
        });
        // The longest choice of the lock field.
        await app.run(() => OwnerRepository(app.db).setLockDelay(0));
        await app.open();
        await check('locked');
        await tester.tap(find.byIcon(Icons.lock_outline));
        await settle(tester);
        for (final (address, extra) in pages) {
          final router = GoRouter.of(
            tester.element(find.byType(Scaffold).first),
          );
          router.go(address, extra: extra);
          await settle(tester);
          expect(
            router.state.uri.toString().split('?').first,
            address.split('?').first,
          );
          await check(address);
        }
        expect(problems.join('\n'), isEmpty);
        handle.dispose();
      });
    }
  }

  for (final language in ['fr', 'en']) {
    for (final begun in [false, true]) {
      testWidgets('first launch: $language, begun: $begun', (tester) async {
        final handle = tester.ensureSemantics();
        await TestApp.start(
          tester,
          unlocked: false,
          signedIn: false,
          accounts: false,
          language: language,
          textScale: 2,
          size: const Size(320, 640),
        );
        if (begun) {
          await tester.tap(find.byType(FilledButton));
        } else {
          // The contrast is measured on whole texts, also where they are hidden
          // below the button.
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, -900),
          );
        }
        await settle(tester);
        expect(find.byIcon(Icons.lock_outline), findsNothing);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  }
}
