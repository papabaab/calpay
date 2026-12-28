import 'package:calpay/core/data/providers.dart';
import 'package:calpay/core/money/format.dart';
import 'package:calpay/features/access/lock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

void main() {
  final locked = find.byIcon(Icons.lock_outline);
  final saveButton = find.widgetWithText(FilledButton, 'Enregistrer');

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first));

  testWidgets('every address leads to quick add while locked', (tester) async {
    await TestApp.start(tester, unlocked: false);
    final paths = <String>[];
    void collect(List<RouteBase> routes, String parent) {
      for (final r in routes) {
        final path = r is GoRoute
            ? (r.path.startsWith('/') ? r.path : '$parent/${r.path}')
            : parent;
        if (r is GoRoute) paths.add(path);
        collect(r.routes, path);
      }
    }

    collect(router(tester).configuration.routes, '');
    expect(paths.length, greaterThan(4));
    for (final path in paths) {
      final address = path.replaceAll(RegExp(':[a-zA-Z]+'), 'x');
      router(tester).go(address);
      await settle(tester);
      expect(locked, findsOneWidget, reason: 'go $address');
      router(tester).push<void>(address);
      await settle(tester);
      expect(locked, findsWidgets, reason: 'push $address');
      router(tester).go('/locked');
      await settle(tester);
    }
  });

  testWidgets('while locked, only names are read and no balance is shown', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await tester.tap(find.text('Transport'));
    await tester.pump();
    await tester.tap(saveButton);
    await settle(tester);
    expect(find.text('5\u00a0000\u00a0FCFA, Transport'), findsOneWidget);
    final reads = app.log.reads.where((s) => s.contains('FROM')).toList();
    expect(await app.savedEntries(), 1);

    expect(reads, isNotEmpty);
    for (final sql in reads) {
      final read = sql.split('FROM').first.toLowerCase();
      expect(read, isNot(contains('balance')), reason: sql);
      expect(read, isNot(contains('amount')), reason: sql);
      expect(read, isNot(contains('*')), reason: sql);
    }
    // Ready for the next one, without leaving the page.
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    await tester.tap(find.text('7'));
    await tester.pump();
    await tester.tap(saveButton);
    await settle(tester);
    expect(await app.savedEntries(), 2);
  });

  testWidgets('the type of purchase is saved as a note, and can be left out', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    Future<void> type(String text) async {
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(tester);
      expect(find.text('000'), findsNothing); // room for the keyboard
      await tester.enterText(find.byType(TextField), text);
    }

    // Between the accounts and the categories.
    final field = tester.getRect(find.byType(TextField));
    expect(field.top, greaterThan(tester.getRect(find.text('Espèces')).bottom));
    expect(field.bottom, lessThan(tester.getRect(find.text('Transport')).top));
    expect(field.height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await type('  Pain et lait ');
    await tester.tap(saveButton); // with the keyboard still open
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    expect(find.text('Pain et lait'), findsNothing); // ready for the next one
    expect(tester.testTextInput.isVisible, isFalse);

    // The amount can come after, once the keyboard is closed.
    await type('Taxi');
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    await tester.tap(find.text('7'));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(saveButton);
    await settle(tester);

    await tester.tap(find.text('9'));
    await tester.pump();
    await tester.tap(saveButton);
    await settle(tester);
    final saved = await app.run(() => app.db.select(app.db.entries).get());
    expect(
      {for (final e in saved) e.amount: e.note},
      {5000: 'Pain et lait', 7: 'Taxi', 9: null},
    );
  });

  // 360 x 723: a Galaxy S21 without its status and navigation bars.
  for (final language in ['fr', 'en']) {
    testWidgets('quick add fits a common phone without scrolling: $language', (
      tester,
    ) async {
      await TestApp.start(
        tester,
        unlocked: false,
        language: language,
        size: const Size(360, 723),
      );
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroll.position.maxScrollExtent, 0);
      expect(
        tester.getBottomLeft(find.text('000')).dy,
        lessThan(tester.getTopLeft(find.byType(FilledButton).last).dy),
      );
    });
  }

  testWidgets('in landscape the last keys are reached by scrolling', (
    tester,
  ) async {
    await TestApp.start(tester, unlocked: false, size: const Size(740, 340));
    await tester.ensureVisible(find.text('5'));
    await settle(tester);
    await tester.tap(find.text('5'));
    await settle(tester);
    await tester.ensureVisible(find.text('000'));
    await settle(tester);
    await tester.tap(find.text('000'));
    await settle(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('amount'))).data,
      formatNumber(5000, 'fr'),
    );
  });

  testWidgets('without an account, quick add says what to do', (tester) async {
    await TestApp.start(tester, unlocked: false, archived: true);
    expect(find.textContaining('premier compte'), findsOneWidget);
  });

  testWidgets('locks again after one minute away, not before', (tester) async {
    final app = await TestApp.start(tester);
    expect(locked, findsNothing);
    await app.leaveFor(const Duration(seconds: 59));
    expect(locked, findsNothing);
    await app.leaveFor(const Duration(seconds: 60));
    expect(locked, findsOneWidget);
    expect(find.text('Cashflow'), findsNothing);
  });

  testWidgets('locks when the clock of the phone went back', (tester) async {
    final app = await TestApp.start(tester);
    await app.leaveFor(const Duration(hours: -1));
    expect(locked, findsOneWidget);
  });

  testWidgets('dialogs, calendars, panels and messages go away on lock', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    final opens = <void Function(BuildContext)>[
      (c) => showDialog<void>(context: c, builder: (_) => const Text('SECRET')),
      (c) => showModalBottomSheet<void>(
        context: c,
        useRootNavigator: true,
        builder: (_) => const Text('SECRET'),
      ),
      (c) => showDatePicker(
        context: c,
        firstDate: DateTime(2020),
        lastDate: DateTime(2027),
        helpText: 'SECRET',
      ),
      (c) => ScaffoldMessenger.of(
        c,
      ).showSnackBar(const SnackBar(content: Text('SECRET'))),
    ];
    for (final open in opens) {
      router(tester).push<void>('/add');
      await settle(tester);
      open(tester.element(find.byType(Scaffold).last));
      await settle(tester);
      expect(find.text('SECRET'), findsOneWidget);
      await app.leaveFor(const Duration(minutes: 2));
      expect(find.text('SECRET'), findsNothing);
      expect(locked, findsOneWidget);
      await tester.tap(locked);
      await settle(tester);
      expect(find.text('Cashflow'), findsWidgets);
    }
  });

  testWidgets('a refused fingerprint stays locked', (tester) async {
    final app = await TestApp.start(tester, unlocked: false);
    app.phoneAnswer = UnlockResult.refused;
    await tester.tap(locked);
    await settle(tester);
    expect(locked, findsOneWidget);
  });

  testWidgets('a phone without protection opens only after a warning', (
    tester,
  ) async {
    final app = await TestApp.start(tester, unlocked: false);
    app.phoneAnswer = UnlockResult.noScreenLock;
    await tester.tap(locked);
    await settle(tester);
    expect(find.text('Ce téléphone n’est pas protégé'), findsOneWidget);
    await tester.tap(find.text('Retour'));
    await settle(tester);
    expect(locked, findsOneWidget);
    await tester.tap(locked);
    await settle(tester);
    await tester.tap(find.text('Ouvrir quand même'));
    await settle(tester);
    expect(locked, findsNothing);
  });

  testWidgets('figures leave the memory on lock', (tester) async {
    final app = await TestApp.start(tester);
    await tester.tap(find.text('Comptes'));
    await settle(tester);
    expect(figure('485 000 FCFA'), findsOneWidget);
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    final provider = accountsProvider;
    // ignore: deprecated_member_use
    bool exists() => scope.exists(provider);
    expect(exists(), isTrue);
    await app.leaveFor(const Duration(minutes: 2));
    expect(exists(), isFalse);
  });
}
