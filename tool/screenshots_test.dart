// Draws the screenshots of the README, from the real pages and invented data:
//   flutter test tool/screenshots_test.dart
// Not in test/: it checks nothing, it writes docs/images/screens/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/recurring_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/features/helpers.dart';

Future<void> loadFont(String name, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(
    name,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

void main() {
  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false;
    await loadFont('HankenGrotesk', 'assets/fonts/HankenGrotesk.ttf');
    final flutter = Platform.environment['FLUTTER_ROOT'];
    await loadFont(
      'MaterialIcons',
      '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  Future<void> addData(TestApp app) => app.run(() async {
    final db = app.db;
    DateTime clock() => app.now;
    await OwnerRepository(db).setAi(true);
    await db.customStatement("UPDATE accounts SET opened_on = '2026-10-01'");
    for (final (french, english) in [('Espèces', 'Cash'), ('Banque', 'Bank')]) {
      await db.customStatement('UPDATE accounts SET name = ? WHERE name = ?', [
        english,
        french,
      ]);
    }
    final entries = EntryRepository(db, clock: clock);
    final accounts = await entries.watchAccountNames().first;
    String account(String name) =>
        accounts.firstWhere((a) => a.name == name).id;
    final all = await db.select(db.categories).get();
    String category(String name) => all.firstWhere((c) => c.name == name).id;

    for (final (day, amount, name, from) in [
      ('2026-10-01', 400000, 'Salary', 'Bank'),
      ('2026-10-06', 310000, 'Housing', 'Bank'),
      ('2026-11-01', 400000, 'Salary', 'Bank'),
      ('2026-11-12', 285000, 'Housing', 'Bank'),
      ('2026-12-01', 400000, 'Salary', 'Bank'),
      ('2026-12-02', 120000, 'Housing', 'Bank'),
      ('2026-12-05', 38000, 'Food', 'Bank'),
      ('2026-12-10', 25000, 'Bills', 'Wave'),
      ('2026-12-14', 21000, 'Transport', 'Cash'),
      ('2026-12-18', 15000, 'Leisure', 'Wave'),
      ('2026-12-20', 30000, 'Family', 'Bank'),
      ('2026-12-23', 24500, 'Food', 'Bank'),
      ('2026-12-25', 6500, 'Transport', 'Bank'),
    ]) {
      await entries.save(
        EntryDraft(
          kind: name == 'Salary' ? EntryKind.income : EntryKind.expense,
          accountId: account(from),
          amount: amount,
          occurredOn: Day.parse(day),
          splits: [(categoryId: category(name), amount: amount)],
        ),
      );
    }
    final budgets = BudgetRepository(db, clock: clock);
    await budgets.set(category('Food'), 75000);
    await budgets.set(category('Transport'), 40000);
    await budgets.set(category('Leisure'), 30000);
    final goals = GoalRepository(db, clock: clock);
    await goals.save(name: 'Laptop', target: 400000, date: Day(2027, 4, 30));
    await goals.move((await goals.watchAll().first).single.id, 150000);
    final recurring = RecurringRepository(db, entries, clock: clock);
    for (final (label, amount, day) in [
      ('Rent', 120000, Day(2027, 1, 2)),
      ('Internet', 25000, Day(2027, 1, 10)),
    ]) {
      await recurring.save(
        RuleDraft(
          kind: EntryKind.expense,
          label: label,
          accountId: account('Bank'),
          amount: amount,
          frequency: Frequency.monthly,
          next: day,
        ),
      );
    }
  });

  testWidgets('screenshots', (tester) async {
    Future<void> shoot(String name) async {
      await settle(tester);
      // Everything on screen, whichever page is on top.
      final view = tester.binding.renderViews.first;
      final screen = view.debugLayer! as OffsetLayer;
      await tester.runAsync(() async {
        final image = await screen.toImage(
          Offset.zero & view.size,
          pixelRatio: 2,
        );
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('docs/images/screens/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await settle(tester);
      await tester.tap(finder);
      await settle(tester);
    }

    Future<void> type(String text) async {
      await tester.enterText(find.byType(TextField), text);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
    }

    final app = await TestApp.start(tester, language: 'en');
    // The app must not be listening: several writes in a row would wait for it.
    await tester.pumpWidget(const SizedBox());
    await addData(app);
    await app.open();

    await type('Taxi to the airport');
    await tap(find.text('Transport'));
    for (final digit in ['4', '5', '0', '0']) {
      await tap(find.text(digit).last);
    }
    await shoot('quick-add');

    await tap(find.byIcon(Icons.lock_outline));
    await tap(find.text('Month'));
    await shoot('cashflow');
    await tap(find.text('Accounts').last);
    await shoot('accounts');
    await tap(find.text('Plan').last);
    await shoot('plan');

    await tap(find.byIcon(Icons.chat_bubble_outline_rounded));
    app.beforeAiAnswer = () async => app.aiAnswer = jsonEncode(
      app.sentToAi.length == 1
          ? {
              'calls': [
                {
                  'function': 'getCategoryTotals',
                  'period': 'month',
                  'date': '2026-12-25',
                  'category': 'Food',
                },
              ],
              'text': null,
            }
          : {
              'calls': <Object>[],
              'text': 'You have spent 62,500 FCFA on food this month.',
            },
    );
    await type('How much did I spend on food this month?');
    await tap(find.byIcon(Icons.arrow_upward_rounded));
    await shoot('assistant');

    app.beforeAiAnswer = () async => app.aiAnswer = jsonEncode([
      for (final (label, amount, category) in [
        ('Lunch', 2500, 'Food'),
        ('Taxi', 1500, 'Transport'),
        ('Cinema', 4000, 'Leisure'),
      ])
        {
          'kind': 'expense',
          'label': label,
          'amount': amount,
          'currency': 'FCFA',
          'date': null,
          'category': category,
          'account': 'Wave',
        },
    ]);
    await tap(find.text('Quick list'));
    await type('Lunch 2500, taxi 1500 and cinema 4000, all with Wave');
    await tap(find.byType(FilledButton).last);
    await shoot('review');
  });
}
