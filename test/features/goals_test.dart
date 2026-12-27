import 'package:calpay/core/data/goal_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final save = find.widgetWithText(FilledButton, 'Enregistrer');
  final setAside = find.widgetWithText(FilledButton, 'Réserver');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<String> goal(
    TestApp app, {
    String name = 'Ordinateur',
    int target = 600000,
    Day? date,
    int saved = 0,
  }) => app.run(() async {
    final goals = GoalRepository(app.db, clock: () => app.now);
    await goals.save(
      name: name,
      target: target,
      date: date ?? Day(2027, 11, 5),
    );
    final id = (await goals.watchAll().first)
        .firstWhere((g) => g.name == name)
        .id;
    if (saved > 0) await goals.move(id, saved);
    return id;
  });

  /// The three figures of the yellow card: available, accounts, set aside.
  Future<List<String>> card(WidgetTester tester) async {
    await tap(tester, find.text('Comptes').last);
    String under(String label) => tester
        .widgetList<Text>(
          find.descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Column))
                .first,
            matching: find.byType(Text),
          ),
        )
        .elementAt(1)
        .data!
        .replaceAll('\u00a0', ' ');
    return [
      for (final l in [
        'Disponible',
        'Total des comptes',
        'Réservé aux objectifs',
      ])
        under(l),
    ];
  }

  testWidgets('a goal is added, filled, emptied and deleted', (tester) async {
    final app = await TestApp.start(tester);
    final before = await card(tester);
    expect(before.last, '0');
    await tap(tester, find.text('Prévoir').last);
    expect(find.textContaining('fixez un montant et une date'), findsOneWidget);
    await tap(tester, find.text('Ajouter un objectif'));
    await tester.enterText(find.byType(TextField).first, 'Ordinateur');
    await tester.enterText(find.byKey(const Key('amount')), '130 000');
    await settle(tester);
    // In a year, unless another date is picked: 13 months with this one.
    expect(figureIn('10 000 par mois jusqu’en décembre 2027'), findsOneWidget);
    await tap(tester, save);
    expect(figureIn('0 sur 130 000'), findsOneWidget);

    await tap(tester, find.text('Ordinateur'));
    expect(find.text('Reprendre'), findsNothing);
    await tap(tester, setAside);
    expect(find.textContaining('montant entier'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '5 000');
    await tester.tap(setAside);
    await tester.tap(setAside, warnIfMissed: false); // too quick a finger
    await settle(tester);
    expect(find.text('Prévoir'), findsWidgets);
    expect(figureIn('5 000 sur 130 000'), findsOneWidget);

    int number(String s) => int.parse(s.replaceAll(RegExp('[^0-9]'), ''));
    final after = await card(tester);
    expect(after[1], before[1]);
    expect(after[2], '5 000');
    expect(number(after[0]), number(before[0]) - 5000);
    expect(await app.savedEntries(), 0);

    await tap(tester, find.text('Prévoir').last);
    await tap(tester, find.text('Ordinateur'));
    await tester.enterText(find.byType(TextField), '5 001');
    await tap(tester, find.text('Reprendre'));
    expect(figureIn('Vous n’avez réservé que 5 000 FCFA.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2 000');
    await tap(tester, find.text('Reprendre'));
    expect(figureIn('3 000 sur 130 000'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(figureIn('5 000 sur 130 000'), findsOneWidget);

    await tap(tester, find.text('Ordinateur'));
    await tap(tester, find.text('Modifier l’objectif'));
    await tap(tester, find.text('Supprimer cet objectif'));
    expect(find.text('Ordinateur'), findsNothing);
    expect(await card(tester), before);
    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(await card(tester), after);
  });

  testWidgets('each card says what remains to be done', (tester) async {
    final app = await TestApp.start(tester);
    await goal(app, saved: 90000);
    await goal(app, name: 'Fête', target: 900, date: Day(2026, 12, 31));
    await goal(app, name: 'Vélo', target: 700, date: Day(2026, 12, 24));
    await goal(app, name: 'Livre', target: 500, saved: 500);
    await tap(tester, find.text('Prévoir').last);
    for (final text in [
      '42 500 par mois jusqu’en novembre 2027',
      '900 à réserver ce mois-ci',
      'Date passée, il manque 700',
      'Objectif atteint',
    ]) {
      expect(figureIn(text), findsOneWidget, reason: text);
    }
    // The calendar opens on a date that is over.
    await tap(tester, find.text('Vélo'));
    await tap(tester, find.text('Modifier l’objectif'));
    await tap(tester, find.text('24 décembre 2026'));
    expect(find.byType(CalendarDatePicker), findsOneWidget);
    await tester.tap(find.text('31').last);
    await settle(tester);
    await tap(tester, save);
    expect(figureIn('700 à réserver ce mois-ci'), findsOneWidget);
  });

  testWidgets('goals are neither shown nor read while locked', (tester) async {
    final app = await TestApp.start(tester);
    await goal(app, saved: 90000);
    await tap(tester, find.text('Prévoir').last);
    expect(find.text('Ordinateur'), findsOneWidget);
    app.log.reads.clear();
    app.now = DateTime(2027, 1, 25, 12);
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.text('Ordinateur'), findsNothing);
    expect(app.log.reads.where((s) => s.contains('goal')), isEmpty);
  });

  testWidgets('without the goals, nothing is called available', (tester) async {
    final app = await TestApp.start(tester);
    await app.run(() => app.db.customStatement('DROP TABLE goal_movements'));
    await tap(tester, find.text('Comptes').last);
    expect(find.text('Disponible'), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  for (final language in ['fr', 'en']) {
    testWidgets('fits a small phone with large text, $language', (
      tester,
    ) async {
      final app = await TestApp.start(
        tester,
        language: language,
        textScale: 2,
        size: const Size(320, 640),
      );
      await goal(app, saved: 90000, name: 'Un très long nom d’objectif');
      await goal(app, name: 'B', date: Day(2026, 12, 1));
      await tap(tester, find.byIcon(Icons.adjust_rounded));
      final name = find.text('Un très long nom d’objectif');
      await tester.scrollUntilVisible(name, 100);
      await tap(tester, name);
      await tap(
        tester,
        find.text(language == 'fr' ? 'Modifier l’objectif' : 'Edit the goal'),
      );
      expect(find.byKey(const Key('amount')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
