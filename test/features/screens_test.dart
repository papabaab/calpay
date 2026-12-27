import 'package:calpay/app/widgets.dart';
import 'package:calpay/core/data/account_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/access/lock.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Labeled)),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field.first);
    await tester.enterText(field.first, text);
    await settle(tester);
  }

  Future<void> pick(WidgetTester tester, String current, String wanted) async {
    await tap(tester, find.text(current).last);
    await tap(tester, find.text(wanted).last);
  }

  Future<void> open(WidgetTester tester, String address) async {
    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).push<void>(address);
    await settle(tester);
  }

  final save = find.widgetWithText(FilledButton, 'Enregistrer');
  bool canSave(WidgetTester tester) =>
      tester.widget<FilledButton>(save).onPressed != null;

  Finder balance(String amount) => figure(amount);

  testWidgets('an entry is added, edited, deleted and brought back', (
    tester,
  ) async {
    await TestApp.start(tester);
    await tap(tester, find.byTooltip('Ajouter une écriture'));
    expect(canSave(tester), isFalse);
    await type(tester, 'Montant', '2500');
    await pick(tester, 'À classer', 'Transport');
    await type(tester, 'Note, facultative', 'Taxi');
    await tap(tester, save);
    expect(find.text('Écriture enregistrée'), findsOneWidget);
    expect(figure('\u22122 500 FCFA'), findsOneWidget);

    await tap(tester, find.text('Transport')); // from the category list
    expect(find.textContaining('de sorties'), findsOneWidget);
    await tap(tester, find.text('Taxi'));
    await tap(tester, find.text('Modifier'));
    expect(find.text('Transport'), findsWidgets);
    await type(tester, 'Montant', '3000');
    await tap(tester, save);
    expect(figure('\u22123 000'), findsOneWidget);

    await tap(tester, find.text('Supprimer'));
    expect(find.text('Taxi'), findsNothing);
    await tap(tester, find.text('Annuler'));
    expect(find.text('Taxi'), findsOneWidget);
  });

  testWidgets('a foreign price is converted, and can be overwritten', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    await open(tester, '/add');
    await pick(tester, 'FCFA', 'EUR');
    await type(tester, 'Montant', '12,50');
    expect(canSave(tester), isFalse);
    await type(tester, '1 EUR en FCFA', '655,957');
    expect(figure('8 199'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('fcfa')), '8300');
    await settle(tester);
    await tap(tester, save);

    final line = (await app.run(
      () => app.db.select(app.db.entries).get(),
    )).single;
    expect(
      (line.amount, line.originalAmount, line.rateMicros),
      (8300, 1250, 655957000),
    );
    // Opened again: still the typed value. The next one gets the last rate.
    await open(tester, '/entry?id=${line.id}');
    expect(figure('8 300'), findsOneWidget);
    expect(find.text('655,957'), findsOneWidget);
    await tap(tester, find.byTooltip('Retour'));
    await open(tester, '/add');
    await pick(tester, 'FCFA', 'EUR');
    expect(find.text('655,957'), findsOneWidget);
  });

  testWidgets('a screen reader finds the amount and the currency', (
    tester,
  ) async {
    await TestApp.start(tester);
    await open(tester, '/add');
    expect(find.semantics.byLabel(RegExp('^Montant')), findsOne);
    expect(find.semantics.byLabel(RegExp('^Devise')), findsOne);
  });

  testWidgets('without an account, the forms say what to do', (tester) async {
    await TestApp.start(tester, archived: true);
    await open(tester, '/add');
    expect(find.textContaining('premier compte'), findsOneWidget);
    expect(canSave(tester), isFalse);
  });

  testWidgets('parts must equal the total before saving', (tester) async {
    final app = await TestApp.start(tester);
    await open(tester, '/add');
    await type(tester, 'Montant', '11400');
    await tap(tester, find.text('Répartir sur plusieurs catégories'));
    final parts = find.descendant(
      of: find.byType(Row),
      matching: find.byType(TextField),
    );
    Finder part(int n) => find.descendant(
      of: find.bySemanticsLabel(RegExp('Montant de la part $n')),
      matching: find.byType(TextField),
    );
    expect(parts, findsWidgets);
    await tester.enterText(part(1), '8900');
    await settle(tester);
    expect(find.textContaining('Il reste'), findsOneWidget);
    expect(canSave(tester), isFalse);
    await tester.enterText(part(2), '2501');
    await settle(tester);
    expect(find.textContaining('dépasse'), findsOneWidget);
    expect(canSave(tester), isFalse);
    await tester.enterText(part(2), '2500');
    await settle(tester);
    await tap(tester, save);
    final saved = await app.run(() => app.db.select(app.db.entrySplits).get());
    expect(saved.map((s) => s.amount), [8900, 2500]);
  });

  testWidgets('a transfer moves money between two accounts', (tester) async {
    await TestApp.start(tester);
    await tap(tester, find.text('Comptes'));
    expect(balance('485 000 FCFA'), findsOneWidget);
    await tap(tester, find.text('Virement entre comptes'));
    await type(tester, 'Montant', '10000');
    await type(tester, 'Frais, comptés comme une dépense', '100');
    await tap(tester, save);
    expect(balance('484 900 FCFA'), findsOneWidget);
    expect(balance('14 900'), findsOneWidget); // Espèces
    expect(balance('70 000'), findsOneWidget); // Wave
  });

  testWidgets('the same account twice cannot be saved', (tester) async {
    await TestApp.start(tester);
    await open(tester, '/add?kind=transfer');
    await type(tester, 'Montant', '10000');
    expect(canSave(tester), isTrue);
    await pick(tester, 'Wave', 'Espèces');
    expect(find.text('Choisissez deux comptes différents.'), findsOneWidget);
    expect(canSave(tester), isFalse);
  });

  testWidgets('an older entry offers to change the opening', (tester) async {
    await TestApp.start(tester);
    await open(tester, '/add');
    await type(tester, 'Montant', '5000');
    await tap(tester, find.text('Aujourd’hui'));
    await tap(tester, find.byIcon(Icons.chevron_left));
    await tap(tester, find.text('20'));
    await tap(tester, save);
    expect(find.textContaining('commence le 1 décembre 2026'), findsOneWidget);
    expect(balance('30 000'), findsOneWidget); // 25 000 + 5 000
    await tap(tester, find.text('Changer l’ouverture'));
    expect(find.text('Écriture enregistrée'), findsOneWidget);
    await tap(tester, find.text('Comptes'));
    expect(balance('485 000 FCFA'), findsOneWidget); // unchanged today
  });

  testWidgets('an account is created, changed and archived', (tester) async {
    await TestApp.start(tester);
    await tap(tester, find.text('Comptes'));
    await tap(tester, find.text('Nouveau compte'));
    await tap(tester, save);
    expect(find.textContaining('1 à 60'), findsOneWidget);
    await type(tester, 'Nom', 'Bitcoin');
    await pick(tester, 'Mobile money', 'Crypto, valeur saisie à la main');
    await type(tester, 'Solde à cette date, en FCFA', '100000');
    await tap(tester, save);
    expect(balance('585 000 FCFA'), findsOneWidget);

    await tap(tester, find.text('Mettre à jour Bitcoin'));
    await tester.enterText(find.byType(TextField), '116000');
    await tap(tester, find.text('Mettre à jour'));
    expect(balance('601 000 FCFA'), findsOneWidget);

    await tap(tester, find.text('Bitcoin'));
    await tap(tester, find.text('Archiver'));
    expect(find.text('Archivés'), findsOneWidget);
    expect(balance('601 000 FCFA'), findsOneWidget);
    expect(find.text('Mettre à jour Bitcoin'), findsNothing);
  });

  testWidgets('categories are added, renamed and archived', (tester) async {
    await TestApp.start(tester);
    await tap(tester, find.byTooltip('Réglages'));
    await tap(tester, find.text('Catégories'));
    await tap(tester, find.text('Nouvelle catégorie'));
    await tester.enterText(find.byType(TextField), 'Sport');
    await tap(tester, save);
    await tap(tester, find.text('Sport'));
    await tap(tester, find.text('Archiver'));
    expect(find.text('Archivés'), findsOneWidget);
    await tap(tester, find.text('Frais'));
    expect(find.text('Archiver'), findsNothing);
    expect(find.textContaining('s’en sert toujours'), findsOneWidget);
  });

  testWidgets('each period has its figures, and the future is closed', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    final entries = EntryRepository(app.db, clock: () => app.now);
    for (final (day, amount) in [(1, 100), (24, 20), (25, 3)]) {
      await app.run(
        () async => entries.save(
          EntryDraft(
            kind: EntryKind.expense,
            accountId: (await entries.watchAccountNames().first).first.id,
            amount: amount,
            occurredOn: Day(2026, 12, day),
          ),
        ),
      );
    }
    await settle(tester);
    for (final (period, total) in [
      ('Jour', 3),
      ('Semaine', 23),
      ('Mois', 123),
      ('Année', 123),
    ]) {
      await tap(tester, find.text(period));
      expect(figure('\u2212$total FCFA'), findsOneWidget, reason: period);
    }
    final next = find.widgetWithIcon(IconButton, Icons.chevron_right_rounded);
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    await tap(tester, find.byTooltip('Période précédente'));
    expect(find.text('Aucune écriture sur cette période.'), findsOneWidget);
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);
  });

  testWidgets('every screen fits a small phone with large text in English', (
    tester,
  ) async {
    // Any overflow fails the test.
    final app = await TestApp.start(
      tester,
      language: 'en',
      textScale: 2,
      size: const Size(360, 640),
    );
    final entries = EntryRepository(app.db, clock: () => app.now);
    final accounts = AccountRepository(app.db, clock: () => app.now);
    final day = Day(2026, 12, 24);
    // One operation at a time: screens read again after each one.
    await app.run(
      () => accounts.save(
        name: 'A very long account name for my savings',
        kind: AccountKind.crypto,
        openingBalance: 123456789,
        openedOn: day,
      ),
    );
    await settle(tester);
    final all = await app.run(() => accounts.watchAll().first);
    await settle(tester);
    final foreign = await app.run(
      () => entries.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: all.first.id,
          amount: 8199,
          occurredOn: day,
          merchant: 'A shop with quite a long name',
          note: 'And a note',
          splits: const [
            (categoryId: BuiltInCategory.fees, amount: 8000),
            (categoryId: null, amount: 199),
          ],
          foreign: (
            currency: Currency.eur,
            amount: 1250,
            rateMicros: 655957000,
          ),
        ),
      ),
    );
    await settle(tester);
    final move = await app.run(
      () => entries.save(
        EntryDraft(
          kind: EntryKind.transfer,
          accountId: all[1].id,
          toAccountId: all.last.id,
          amount: 5,
          fee: 1,
          occurredOn: day,
        ),
      ),
    );
    await settle(tester);
    for (final tab in ['Accounts', 'Plan', 'Assistant', 'Cashflow']) {
      await tester.tap(find.text(tab).last);
      await settle(tester);
      expect(find.text(tab), findsNWidgets(2)); // title and tab
    }
    for (final period in ['Day', 'Week', 'Year', 'Month']) {
      await tap(tester, find.text(period));
    }
    for (final (address, title) in [
      ('/add', 'Add'),
      ('/add?kind=transfer', 'Add'),
      ('/entry?id=$foreign', 'Edit entry'),
      ('/entry?id=$move', 'Edit entry'),
      ('/entries?kind=month&day=2026-12-01', 'Entries'),
      ('/account', 'New account'),
      ('/settings', 'Settings'),
      ('/categories', 'Categories'),
    ]) {
      await open(tester, address);
      expect(find.text(title), findsWidgets, reason: address);
      if (address.startsWith('/entries')) {
        await tap(tester, find.text('A shop with quite a long name'));
        expect(find.text('Delete'), findsOneWidget);
      }
      GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
      await settle(tester);
    }
  });

  for (final language in ['fr', 'en']) {
    testWidgets(
      'every panel fits a small phone, large text and a keyboard: $language',
      (tester) async {
        final t = lookupAppLocalizations(Locale(language));
        // Any overflow fails the test. Buttons must be reachable by scrolling.
        final app = await TestApp.start(
          tester,
          unlocked: false,
          language: language,
          textScale: 2,
          size: const Size(360, 640),
        );
        Future<void> closed(String button) async {
          await tap(tester, find.text(button).last);
          expect(find.byType(SheetBody), findsNothing, reason: button);
        }

        app.phoneAnswer = UnlockResult.noScreenLock;
        await tap(tester, find.byIcon(Icons.lock_outline));
        expect(find.byType(SheetBody), findsOneWidget);
        await closed(t.openAnyway);

        await app.run(
          () => AccountRepository(app.db, clock: () => app.now).save(
            name: 'A very long account name for my savings',
            kind: AccountKind.crypto,
            openingBalance: 123456789,
            openedOn: Day(2026, 12, 24),
          ),
        );
        await settle(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tap(tester, find.text(t.navAccounts).last);
        final update = find.textContaining(t.updateValueOf('A very long'));
        await tester.scrollUntilVisible(update, 200);
        await tap(tester, update);
        await tester.enterText(find.byType(TextField), 'x');
        await closed(t.cancel);

        await open(tester, '/categories');
        await tap(tester, find.text(t.newCategory));
        await closed(t.cancel);
        await tester.scrollUntilVisible(
          find.text('Transport'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await tap(tester, find.text('Transport'));
        await closed(t.archive);

        await open(tester, '/add');
        await type(tester, t.amount, '5000');
        await tap(
          tester,
          find.text(t.today[0].toUpperCase() + t.today.substring(1)),
        );
        await tap(tester, find.byIcon(Icons.chevron_left));
        await closed('20');
        await tap(tester, find.widgetWithText(FilledButton, t.save));
        expect(find.byType(SheetBody), findsOneWidget);
        await closed(t.cancel);
      },
    );
  }
}
