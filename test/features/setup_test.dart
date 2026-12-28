import 'package:calpay/core/data/account_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

void main() {
  final begin = find.text('Commencer');
  final accountsTitle = find.text('Vos comptes aujourd’hui');
  final unlock = find.byIcon(Icons.lock_outline);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  void onlyShows(WidgetTester tester, Finder page) {
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    for (final path in ['/cashflow', '/locked', '/accounts', '/settings']) {
      router.go(path);
      expect(page, findsOneWidget, reason: path);
    }
  }

  Future<List<AccountInfo>> saved(TestApp app) =>
      app.run(() => AccountRepository(app.db).watchAll().first);

  testWidgets('first launch: no account, type the balances, use the app', (
    tester,
  ) async {
    final app = await TestApp.start(
      tester,
      signedIn: false,
      accounts: false,
      unlocked: false,
    );
    expect(find.textContaining('Aucun compte'), findsOneWidget);
    onlyShows(tester, begin);
    await settle(tester);
    expect(begin, findsOneWidget);

    await tap(tester, begin);
    expect(accountsTitle, findsOneWidget);
    onlyShows(tester, accountsTitle);
    await settle(tester);

    final fields = find.byType(TextField);
    await tap(tester, find.text('Continuer'));
    expect(find.textContaining('au moins un compte'), findsOneWidget);
    await tester.enterText(fields.at(2), '-'); // bank: not a number yet
    await tap(tester, find.text('Continuer'));
    expect(await saved(app), isEmpty);

    await tester.enterText(fields.at(2), '-400 000');
    await tester.enterText(fields.at(0), '25 000');
    await tester.enterText(fields.at(3), '0');
    await settle(tester);
    expect(figure('\u2212375 000 FCFA'), findsOneWidget);
    await tap(tester, find.text('Continuer'));
    await tester.tap(find.text('Continuer sans l’IA'));
    await settle(tester);
    expect(find.text('Cashflow'), findsWidgets);
    expect(
      [for (final a in await saved(app)) (a.name, a.balance)],
      [('Espèces', 25000), ('Banque', -400000), ('Crypto', 0)],
    );
  });

  testWidgets('the whole app works without Google nor internet', (
    tester,
  ) async {
    final app = await TestApp.start(
      tester,
      signedIn: false,
      accounts: false,
      unlocked: false,
    );
    app.online = false;
    await tap(tester, begin);

    // Stopped before the accounts: nothing was kept, so it starts again.
    await app.open();
    await tap(tester, begin);
    await tester.enterText(find.byType(TextField).first, '0');
    await tap(tester, find.text('Continuer'));

    await app.open();
    expect(unlock, findsOneWidget);
    await tester.tap(find.text('7'));
    await tester.pump();
    await tap(tester, find.text('Enregistrer'));
    expect(await app.savedEntries(), 1);
    await tap(tester, unlock);
    expect(find.text('Cashflow'), findsWidgets);
    expect(app.askedGoogle, 0);
  });

  testWidgets('without AI nor Drive, as on iPhone, nothing leads to them', (
    tester,
  ) async {
    final app = await TestApp.start(
      tester,
      signedIn: false,
      accounts: false,
      unlocked: false,
      iphone: true,
    );
    await tap(tester, begin);
    await tester.enterText(find.byType(TextField).first, '0');
    await tap(tester, find.text('Continuer'));
    expect(find.text('Cashflow'), findsWidgets); // no notice about the AI
    expect(find.text('Assistant'), findsNothing);
    await tap(tester, find.byTooltip('Ajouter une écriture'));
    expect(find.text('Reçu'), findsOneWidget);
    expect(find.text('Liste rapide'), findsNothing);
    await app.open();
    await tap(tester, unlock);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    expect(find.text('Créer une sauvegarde'), findsOneWidget);
    expect(find.textContaining('Google'), findsNothing);
    expect(find.textContaining('IA'), findsNothing);
  });

  for (final (size, scale) in [
    (const Size(360, 640), 2.0),
    (const Size(740, 340), 1.0),
  ]) {
    testWidgets('both pages fit $size with text x$scale', (tester) async {
      // Any overflow fails the test.
      await TestApp.start(
        tester,
        signedIn: false,
        accounts: false,
        unlocked: false,
        size: size,
        textScale: scale,
      );
      await tap(tester, begin);
      await tap(tester, find.text('Continuer'));
      expect(accountsTitle, findsOneWidget);
      // On a phone held sideways, the keyboard takes the room of the title. The
      // field being typed in stays, and so does its keyboard.
      await tap(tester, find.byType(TextField).first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await settle(tester);
      expect(accountsTitle, size.width > 700 ? findsNothing : findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(find.byType(TextField).first, '500');
      expect(find.text('500'), findsOneWidget);
    });
  }
}
