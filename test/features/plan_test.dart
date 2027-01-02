import 'package:calpay/app/widgets.dart';
import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final save = find.widgetWithText(FilledButton, 'Enregistrer');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> budget(TestApp app, String name, int limit) => app.run(() async {
    final id = (await EntryRepository(
      app.db,
    ).watchExpenseCategoryNames().first).firstWhere((c) => c.name == name).id;
    await BudgetRepository(app.db, clock: () => app.now).set(id, limit);
  });

  Future<void> spend(TestApp app, String name, int amount) => app.run(() async {
    final entries = EntryRepository(app.db, clock: () => app.now);
    final id = (await entries.watchExpenseCategoryNames().first)
        .firstWhere((c) => c.name == name)
        .id;
    await entries.save(
      EntryDraft(
        kind: EntryKind.expense,
        accountId: (await entries.watchAccountNames().first).first.id,
        amount: amount,
        occurredOn: Day.of(app.now),
        splits: [(categoryId: id, amount: amount)],
      ),
    );
  });

  testWidgets('a budget is set, changed and removed from Prévoir', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    await spend(app, 'Transport', 6800);
    await tap(tester, find.text('Prévoir'));
    expect(find.textContaining('Aucun budget'), findsOneWidget);

    await tap(tester, find.text('Transport'));
    await tap(tester, save);
    expect(find.textContaining('montant entier'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '10 000');
    await tap(tester, save);
    expect(find.textContaining('Aucun budget'), findsNothing);
    expect(figure('6 800 / 10 000'), findsOneWidget);
    expect(figureIn('Il reste 3 200.'), findsOneWidget);

    await tap(tester, find.text('Transport'));
    await tester.enterText(find.byType(TextField).first, '6000');
    await tap(tester, save);
    expect(figureIn('Dépassé de 800.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tap(tester, find.text('Transport'));
    await tap(tester, find.text('Retirer ce budget'));
    expect(find.textContaining('Aucun budget'), findsOneWidget);
  });

  testWidgets('a budget takes what was spent before its period', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    await app.run(
      () => app.db.customStatement(
        "UPDATE accounts SET opened_on = '2026-11-01'",
      ),
    );
    app.now = DateTime(2026, 11, 29, 12);
    await spend(app, 'Transport', 1500);
    app.now = DateTime(2026, 12, 25, 12);
    await spend(app, 'Transport', 2000);
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.text('Transport'));
    expect(find.text('Mois'), findsOneWidget); // by default
    expect(find.text('Budget en FCFA, Décembre 2026'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '10000');

    // The calendar opens on the last day before the month.
    await tap(tester, find.text('Reprendre depuis une date'));
    await tap(tester, find.text('29'));
    expect(
      find.text('Dépensé du 29 novembre 2026 au 30 novembre 2026.'),
      findsOneWidget,
    );
    expect(find.text('1\u00a0500'), findsOneWidget);

    // 29 November is inside the half-year: it would count twice.
    await tap(tester, find.text('Mois'));
    await tap(tester, find.text('Semestre').last);
    expect(find.text('1\u00a0500'), findsNothing);
    expect(find.textContaining('Dépensé du'), findsNothing);
    await tap(tester, find.text('Semestre'));
    await tap(tester, find.text('Mois').last);

    // By hand, refused then accepted.
    await tester.enterText(find.byType(TextField).last, '99999999999999');
    await tap(tester, save);
    expect(find.textContaining('montant entier'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '1200');
    await tap(tester, save);
    expect(figure('3 200 / 10 000'), findsOneWidget);
    expect(
      figureIn('Décembre 2026 · dont 1 200 dépensés avant'),
      findsOneWidget,
    );

    // Kept when the amount changes.
    await tap(tester, find.text('Transport'));
    await tester.enterText(find.byType(TextField).first, '20000');
    await tap(tester, save);
    expect(figure('3 200 / 20 000'), findsOneWidget);

    // A budget by week, once removed, does not set the period of the next one.
    await tap(tester, find.text('Transport'));
    await tap(tester, find.text('Mois'));
    await tap(tester, find.text('Semaine').last);
    await tap(tester, save);
    await tap(tester, find.text('Transport'));
    expect(find.text('Semaine'), findsOneWidget);
    await tap(tester, find.text('Retirer ce budget'));
    await tap(tester, find.text('Transport'));
    expect(find.text('Mois'), findsOneWidget);
  });

  testWidgets('quick add stays silent, then the unlocked app tells', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    await budget(app, 'Transport', 5000);
    await app.leaveFor(const Duration(minutes: 2));
    app.log.reads.clear();
    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await tester.tap(find.text('Transport'));
    await tester.pump();
    await tester.tap(save);
    await settle(tester);
    expect(await app.savedEntries(), 1);
    expect(find.textContaining('budget'), findsNothing);
    expect(app.log.reads.where((s) => s.contains('budget')), isEmpty);

    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect(find.textContaining('Transport : 100 % du budget.'), findsOneWidget);
    // Told once.
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('the entry form tells it with "saved"', (tester) async {
    final app = await TestApp.start(tester);
    await budget(app, 'Alimentation', 1000);
    await spend(app, 'Alimentation', 700);
    await tap(tester, find.byIcon(Icons.add));
    await tester.enterText(find.byType(TextField).first, '100');
    await settle(tester);
    await tap(tester, find.byType(Picker).last);
    await tester.tap(find.text('Alimentation').last);
    await settle(tester);
    await tap(tester, save);
    expect(
      find.text(
        'Écriture enregistrée\nAlimentation : 80 % du budget. Il reste 200.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('alerts are turned off in Settings', (tester) async {
    final app = await TestApp.start(tester);
    await budget(app, 'Transport', 100);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    await tap(tester, find.byType(Switch).first);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    await app.leaveFor(const Duration(minutes: 2));
    await spend(app, 'Transport', 100);
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
  });

  for (final language in ['fr', 'en']) {
    testWidgets('fits a small phone with large text: $language', (
      tester,
    ) async {
      final app = await TestApp.start(
        tester,
        language: language,
        textScale: 2,
        size: const Size(320, 640),
      );
      final food = language == 'fr' ? 'Alimentation' : 'Food';
      await budget(app, food, 999999999);
      await spend(app, food, 899999999);
      await tap(tester, find.byIcon(Icons.adjust_rounded));
      await tester.scrollUntilVisible(find.text(food), 100);
      await tap(tester, find.text(food));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }
}
