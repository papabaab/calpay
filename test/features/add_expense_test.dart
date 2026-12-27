import 'package:calpay/app/app.dart';
import 'package:calpay/core/db/open.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  String amount(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('amount'))).data!;

  testWidgets('an expense typed in quick add appears in the month', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    final save = find.widgetWithText(FilledButton, 'Enregistrer');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.tap(find.text('0').last); // a leading zero is ignored
    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await tester.pump();
    expect(amount(tester), '5\u00a0000');
    await tester.tap(find.bySemanticsLabel('Effacer le dernier chiffre'));
    await tester.pump();
    expect(amount(tester), '500');

    await tester.tap(find.text('Wave'));
    await tester.tap(find.text('Transport'));
    await tester.pump();
    await tester.tap(save);
    await settle(tester);

    expect(await app.savedEntries(), 1);
    await tester.tap(find.text('Déverrouiller'));
    await settle(tester);
    expect(figure('\u2212500 FCFA'), findsOneWidget);
  });

  testWidgets('a failed save keeps what was typed and saves nothing', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    await tester.tap(find.text('7'));
    await tester.pump();
    await app.run(
      () => app.db.customStatement(
        'CREATE TRIGGER fail BEFORE INSERT ON entry_splits '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      ),
    );
    await tester.tap(find.text('Enregistrer'));
    await settle(tester);
    expect(find.textContaining('Votre saisie est conservée'), findsOneWidget);
    expect(amount(tester), '7');
    expect(await app.savedEntries(), 0);
  });

  testWidgets('a lost key explains itself and can be retried', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('fr')];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    var tries = 0;
    await tester.pumpWidget(
      AppStart(
        open: () async {
          tries++;
          throw const DatabaseKeyLost();
        },
      ),
    );
    await settle(tester);
    expect(find.textContaining('ne peuvent pas être ouvertes'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    await settle(tester);
    expect(tries, 2);
  });
}
