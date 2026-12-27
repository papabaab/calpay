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
    expect(find.text('Budgets : Décembre 2026'), findsOneWidget);

    await tap(tester, find.text('Transport'));
    await tap(tester, save);
    expect(find.textContaining('montant entier'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '10 000');
    await tap(tester, save);
    expect(find.textContaining('Aucun budget'), findsNothing);
    expect(figure('6 800 / 10 000'), findsOneWidget);
    expect(figureIn('Il reste 3 200.'), findsOneWidget);

    await tap(tester, find.text('Transport'));
    await tester.enterText(find.byType(TextField), '6000');
    await tap(tester, save);
    expect(figureIn('Dépassé de 800.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tap(tester, find.text('Transport'));
    await tap(tester, find.text('Retirer ce budget'));
    expect(find.textContaining('Aucun budget'), findsOneWidget);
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
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
