import 'package:calpay/core/data/budget_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/recurring_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final save = find.widgetWithText(FilledButton, 'Enregistrer');
  final confirm = find.widgetWithText(FilledButton, 'Confirmer');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> addRule(
    TestApp app, {
    String label = 'Loyer',
    String category = 'Logement',
    int amount = 5000,
    Day? next,
  }) => app.run(() async {
    final entries = EntryRepository(app.db, clock: () => app.now);
    await RecurringRepository(app.db, entries, clock: () => app.now).save(
      RuleDraft(
        kind: EntryKind.expense,
        label: label,
        accountId: (await entries.watchAccountNames().first).first.id,
        categoryId: (await entries.watchExpenseCategoryNames().first)
            .firstWhere((c) => c.name == category)
            .id,
        amount: amount,
        frequency: Frequency.monthly,
        next: next ?? Day.of(app.now),
      ),
    );
  });

  testWidgets('add a rule due today, confirm it, undo, then skip it', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.text('Ajouter une saisie récurrente'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'Forfait téléphone');
    await tester.enterText(find.byKey(const Key('amount')), '5 000');
    await settle(tester);
    await tap(tester, save);

    expect(find.text('Forfait téléphone'), findsOneWidget);
    expect(find.textContaining('Prévu aujourd’hui, avec'), findsOneWidget);
    expect(find.textContaining('dans 31 jours'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );
    expect(await app.savedEntries(), 0);

    await tap(tester, confirm);
    expect(confirm, findsNothing);
    expect(
      figureIn('Forfait téléphone : 5 000 FCFA enregistrés'),
      findsOneWidget,
    );
    expect(await app.savedEntries(), 1);

    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(confirm, findsOneWidget);

    await tap(tester, find.text('Ignorer'));
    expect(confirm, findsNothing);
    final left = await app.run(
      () => (app.db.select(
        app.db.entries,
      )..where((e) => e.deletedAt.isNull())).get(),
    );
    expect(left, isEmpty);
  });

  testWidgets('another amount, with the budget warning', (tester) async {
    final app = await TestApp.start(tester);
    await app.run(() async {
      final home =
          (await EntryRepository(app.db).watchExpenseCategoryNames().first)
              .firstWhere((c) => c.name == 'Logement');
      await BudgetRepository(app.db, clock: () => app.now).set(home.id, 10000);
    });
    await addRule(app);
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.text('Autre montant ou autre date'));
    await tester.enterText(find.byType(TextField), '9 000');
    await tester.tap(confirm.last);
    await settle(tester);
    expect(
      figureIn('Loyer : 9 000 FCFA enregistrés\nLogement : 90 % du budget.'),
      findsOneWidget,
    );
    // The rule keeps its amount.
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await settle(tester);
    expect(figureIn('\u22125 000'), findsOneWidget);
  });

  testWidgets('a rule is changed, deleted, and brought back', (tester) async {
    final app = await TestApp.start(tester);
    await addRule(app, next: Day(2026, 12, 31));
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.textContaining('dans 6 jours'));
    expect(find.text('Modifier la saisie récurrente'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('amount')), '6000');
    await settle(tester);
    await tap(tester, save);
    expect(figure('\u22126 000'), findsOneWidget);

    await tap(tester, find.textContaining('dans 6 jours'));
    await tap(tester, find.text('Supprimer cette saisie récurrente'));
    expect(find.textContaining('dans 6 jours'), findsNothing);
    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(find.textContaining('dans 6 jours'), findsOneWidget);
  });

  testWidgets('nothing is created or read while locked', (tester) async {
    final app = await TestApp.start(tester);
    await addRule(app, next: Day(2026, 12, 31));
    app.now = DateTime(2027, 2, 28, 12);
    await settle(tester); // the open app has read the new rule
    app.log.reads.clear();
    await app.leaveFor(const Duration(minutes: 2));
    Future<int> created() async =>
        (await app.run(() => app.db.select(app.db.occurrences).get())).length;
    expect(
      app.log.reads.where(
        (s) => RegExp('recurring|occurrences|budgets|amount').hasMatch(s),
      ),
      isEmpty,
    );
    expect(find.textContaining('Loyer'), findsNothing);
    expect(await created(), 0);

    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect(await created(), 3);
    await tap(tester, find.text('Prévoir'));
    expect(confirm, findsNWidgets(3));
  });

  testWidgets('a new day is seen when the open app comes back', (tester) async {
    final app = await TestApp.start(tester);
    await addRule(app, next: Day(2026, 12, 26));
    await tap(tester, find.text('Prévoir'));
    expect(find.textContaining('demain'), findsOneWidget);
    app.now = DateTime(2026, 12, 25, 23, 59, 50);
    await app.leaveFor(const Duration(seconds: 20));
    await settle(tester);
    expect(confirm, findsOneWidget);
  });

  testWidgets('reminders follow the rules', (tester) async {
    final app = await TestApp.start(tester);
    expect(app.askedToRemind, 0);
    await addRule(app, next: Day(2026, 12, 31));
    await addRule(app, label: 'Internet', next: Day(2027, 1, 31));
    await settle(tester);
    expect(
      [for (final r in app.reminders.take(3)) '${r.at} ${r.title}, ${r.text}'],
      [
        '2026-12-30 09:00:00.000 Loyer, Prévu jeudi 31 décembre',
        '2027-01-30 09:00:00.000 Loyer, Internet, Prévu dimanche 31 janvier',
        '2027-02-27 09:00:00.000 Loyer, Internet, Prévu dimanche 28 février',
      ],
    );
    expect(app.reminders.map((r) => r.id).toSet(), hasLength(12));
    expect('${app.reminders}', isNot(matches('5.?000')));
    expect(app.askedToRemind, 1);

    // Moved, deleted, then brought back.
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.textContaining('dans 6 jours'));
    expect(find.textContaining('Un rappel arrive la veille'), findsOneWidget);
    await tap(tester, find.text('Semaine'));
    await tap(tester, save);
    expect(app.reminders[1].at, DateTime(2027, 1, 6, 9));
    await tap(tester, find.textContaining('dans 6 jours'));
    await tap(tester, find.text('Supprimer cette saisie récurrente'));
    expect(app.reminders.map((r) => r.title).toSet(), {'Internet'});
    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(app.reminders.first.title, 'Loyer');

    // Locked, nothing moves. The question is not asked again.
    final before = app.reminders;
    app.now = DateTime(2027, 1, 7);
    await app.leaveFor(const Duration(minutes: 2));
    expect(app.reminders, same(before));
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect(app.reminders.first.at, DateTime(2027, 1, 13, 9));

    // Later than 9 the day before, Android has perhaps not shown it yet.
    app.now = DateTime(2027, 1, 13, 9, 30);
    await app.leaveFor(Duration.zero);
    expect(app.reminders.first.at, DateTime(2027, 1, 13, 9));
    expect(app.askedToRemind, 1);
  });

  testWidgets('rules made before reminders existed get theirs', (tester) async {
    final app = await TestApp.start(tester);
    await app.leaveFor(const Duration(minutes: 2));
    await addRule(app, next: Day(2026, 12, 31));
    await settle(tester);
    expect((app.reminders.length, app.askedToRemind), (0, 0));
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect((app.reminders.length, app.askedToRemind), (12, 1));
  });

  testWidgets('a rule says when Android blocks its reminder', (tester) async {
    final app = await TestApp.start(tester);
    app.mayRemind = false;
    await addRule(app, next: Day(2026, 12, 31));
    await tap(tester, find.text('Prévoir'));
    await tap(tester, find.textContaining('dans 6 jours'));
    expect(find.textContaining('Pas de rappel'), findsOneWidget);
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
      await addRule(
        app,
        label: 'Abonnement internet de la maison familiale',
        category: language == 'fr' ? 'Logement' : 'Housing',
        amount: 999999999,
      );
      await tap(tester, find.byIcon(Icons.adjust_rounded));
      await tap(
        tester,
        find.text(
          language == 'fr'
              ? 'Autre montant ou autre date'
              : 'Another amount or date',
        ),
      );
      await tap(tester, find.text(language == 'fr' ? 'Annuler' : 'Cancel'));
      await tap(
        tester,
        find.textContaining('dans 31 jours').evaluate().isEmpty
            ? find.textContaining('in 31 days')
            : find.textContaining('dans 31 jours'),
      );
      expect(find.byKey(const Key('amount')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
