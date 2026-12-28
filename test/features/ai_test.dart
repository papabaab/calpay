import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final notice = find.text('Avant d’utiliser l’IA');
  final agree = find.text('Accepter et activer l’IA');
  final refuse = find.text('Continuer sans l’IA');
  final send = find.text('Préparer les écritures');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> quickList(WidgetTester tester) =>
      tap(tester, find.text('Liste rapide'));

  test('the gateway sends nothing without the agreement', () async {
    var agreed = false;
    var sent = 0;
    var answer = '[]';
    final ai = AiGateway(
      agreed: () async => agreed,
      send: (_) async {
        sent++;
        return answer;
      },
    );
    Future<void> ask() => ai.readList('Taxi 500', (
      accounts: [],
      expense: [],
      income: [],
    ), Day(2026, 12, 25));
    await expectLater(ask(), throwsA(AiProblem.off));
    expect(sent, 0);
    agreed = true;
    await ask();
    expect(sent, 1);
    for (answer in [' \n', 'Sorry', '{"label": "Taxi"}', '["Taxi"]', 'null']) {
      await expectLater(ask(), throwsA(AiProblem.unusable), reason: answer);
    }
    agreed = false;
    await expectLater(ask(), throwsA(AiProblem.off));
    expect(sent, 6);
  });

  test('a failure is named without its text', () {
    expect(
      aiErrorKind(
        FirebaseException(
          plugin: 'firebase_app_check',
          code: 'unknown',
          message: 'Error returned from API. code: 403 body: secret text',
        ),
      ),
      'firebase_app_check/unknown 403',
    );
    expect(aiErrorKind(StateError('Lunch 2500 (-9)')), 'StateError -9');
    expect(aiErrorKind(StateError('Lunch 2500')), 'StateError');
  });

  testWidgets('refused, then agreed, then turned off', (tester) async {
    final app = await TestApp.start(tester);
    expect(notice, findsNothing); // data was there before the AI
    await tap(tester, find.text('Assistant').last);
    expect(find.textContaining('L’IA est désactivée'), findsOneWidget);
    expect(send, findsNothing);

    await tap(tester, find.text('Activer l’IA'));
    expect(find.textContaining('des personnes peuvent les relire'), findsOne);
    await tap(tester, refuse);
    expect(send, findsNothing);

    await tap(tester, find.text('Activer l’IA'));
    await tap(tester, agree);
    expect(app.sentToAi, isEmpty); // agreeing sends nothing by itself
    await quickList(tester);
    await tester.enterText(find.byType(TextField), 'Bonjour');
    await tap(tester, send);
    expect(app.sentToAi, hasLength(1));
    expect(find.textContaining('Aucune écriture trouvée'), findsOneWidget);

    await tap(tester, find.text('Cashflow').last);
    await tap(tester, find.byIcon(Icons.tune_rounded));
    final ai = find.byType(Switch).last;
    expect(tester.widget<Switch>(ai).value, isTrue);
    await tap(tester, ai);
    expect(tester.widget<Switch>(ai).value, isFalse);
    expect(await app.run(OwnerRepository(app.db).aiAgreed), isFalse);

    // On again only through the notice.
    await tap(tester, ai);
    expect(notice, findsOneWidget);
    await tap(tester, refuse);
    expect(tester.widget<Switch>(ai).value, isFalse);
    expect(app.sentToAi, hasLength(1));
  });

  testWidgets('each problem is explained, and the rest works', (tester) async {
    final app = await TestApp.start(tester);
    await app.run(() => OwnerRepository(app.db).setAi(true));
    await tap(tester, find.text('Assistant').last);
    await quickList(tester);
    await tester.enterText(find.byType(TextField), 'Taxi 500');
    for (final (answer, text) in [
      (AiProblem.offline, 'Pas de connexion'),
      (AiProblem.quota, 'demandes gratuites'),
      (AiProblem.unusable, 'pas donné de réponse utilisable'),
      ('', 'pas donné de réponse utilisable'),
      (AiProblem.unavailable, 'ne répond pas pour le moment'),
      (StateError('unexpected'), 'ne répond pas pour le moment'),
    ]) {
      app.aiAnswer = answer;
      await tap(tester, send);
      expect(find.textContaining(text), findsOneWidget, reason: '$answer');
      expect(find.text('Taxi 500'), findsOneWidget); // to send again
    }
    await tap(tester, find.byIcon(Icons.add));
    await tester.enterText(find.byType(TextField).first, '100');
    await settle(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Enregistrer'));
    expect(await app.savedEntries(), 1);
  });

  for (final (agrees, answer) in [(true, agree), (false, refuse)]) {
    testWidgets('a new owner sees the notice once: agrees $agrees', (
      tester,
    ) async {
      final app = await TestApp.start(tester, unlocked: false, accounts: false);
      await tap(tester, find.text('Commencer'));
      await tester.enterText(find.byType(TextField).first, '500');
      await tap(tester, find.text('Continuer'));
      expect(notice, findsOneWidget);
      await tap(tester, answer);
      expect(notice, findsNothing);
      expect(find.text('Cashflow'), findsWidgets);
      expect(await app.run(OwnerRepository(app.db).aiAgreed), agrees);
      await app.open();
      expect(notice, findsNothing);
      expect(app.sentToAi, isEmpty);
    });
  }

  testWidgets('the notice gives way to the lock', (tester) async {
    final app = await TestApp.start(tester);
    await tap(tester, find.text('Assistant').last);
    await tap(tester, find.text('Activer l’IA'));
    await app.leaveFor(const Duration(minutes: 2));
    expect(notice, findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(await app.run(OwnerRepository(app.db).aiAgreed), isFalse);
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
      app.aiAnswer = AiProblem.quota;
      await tap(tester, find.byIcon(Icons.chat_bubble_outline_rounded));
      await tap(tester, find.byType(FilledButton));
      await tap(tester, find.byType(FilledButton));
      await tap(
        tester,
        find.text(language == 'fr' ? 'Liste rapide' : 'Quick list'),
      );
      await tester.enterText(find.byType(TextField), 'Taxi 500');
      await tap(tester, find.byType(FilledButton));
      expect(app.sentToAi, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }
}
