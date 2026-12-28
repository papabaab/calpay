import 'dart:async';

import 'package:calpay/app/widgets.dart';
import 'package:calpay/core/data/category_repository.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/receipt_repository.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/entries/review_page.dart';
import 'package:calpay/features/receipts/crop_page.dart';
import 'package:calpay/features/receipts/photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

/// Asked by the owner after version 1: fixed headers with the settings, hidden
/// amounts, and categories in the order of their choice.
void main() {
  final settings = find.byTooltip('Réglages');

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await settle(tester);
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last));

  testWidgets('the header stays in place, with the settings', (tester) async {
    // Small enough for every page to scroll.
    final app = await TestApp.start(tester, size: const Size(360, 480));
    await app.run(() => OwnerRepository(app.db).setAi(true));
    await settle(tester);

    Future<void> check(String page) async {
      final header = find.byType(PageHeader).last;
      final place = tester.getRect(header);
      await tester.dragFrom(const Offset(8, 300), const Offset(0, -200));
      await settle(tester);
      expect(tester.getRect(header), place, reason: page);
      // At the right, in the middle when the title takes two lines.
      expect(tester.getRect(settings).right, 340, reason: page);
      expect(tester.getCenter(settings).dy, place.center.dy, reason: page);
      await tap(tester, settings);
      expect(find.widgetWithText(PageHeader, 'Réglages'), findsOneWidget);
      expect(settings, findsNothing, reason: 'already there');
      router(tester).pop();
      await settle(tester);
      expect(settings, findsOneWidget, reason: page);
    }

    for (final tab in ['/cashflow', '/accounts', '/plan', '/assistant']) {
      router(tester).go(tab);
      await settle(tester);
      await check(tab);
    }
    for (final page in [
      '/add',
      '/recurring',
      '/goal',
      '/account',
      '/receipts',
      '/entries?kind=month&day=2026-12-01',
    ]) {
      router(tester).push<void>(page);
      await settle(tester);
      await check(page);
      router(tester).pop();
      await settle(tester);
    }
  });

  testWidgets('from a page of the settings, the button goes back to them', (
    tester,
  ) async {
    await TestApp.start(tester);
    for (final page in ['/categories', '/ai']) {
      await tap(tester, settings);
      router(tester).push<void>(page);
      await settle(tester);
      await tap(tester, settings);
      expect(find.widgetWithText(PageHeader, 'Réglages'), findsOneWidget);
      // One step back is the page before the settings, not a second copy.
      router(tester).pop();
      await settle(tester);
      expect(find.widgetWithText(PageHeader, 'Cashflow'), findsOneWidget);
    }
  });

  testWidgets('the locked page has no way to the settings', (tester) async {
    await TestApp.start(tester, unlocked: false);
    expect(find.text('Calpay'), findsOneWidget);
    expect(settings, findsNothing);
  });

  testWidgets('amounts are hidden until the eye is touched, and after a lock', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await TestApp.start(
      tester,
      amountsShown: false,
      size: const Size(390, 1200),
    );
    await app.run(() async {
      final entries = EntryRepository(app.db, clock: () => app.now);
      await entries.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: (await entries.watchAccountNames().first).first.id,
          amount: 27500,
          occurredOn: Day(2026, 12, 25),
        ),
      );
    });
    await settle(tester);

    // Neither on screen nor said by a screen reader.
    void hidden() {
      expect(find.text(hiddenAmount), findsWidgets);
      expect(find.textContaining(RegExp(r'\d{3}')), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'\d{3}')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Montant masqué')), findsWidgets);
    }

    Future<void> tab(String name) => tap(tester, find.text(name).last);

    // The net amount, both sides, and one category.
    expect(find.text(hiddenAmount), findsNWidgets(4));
    expect(figureIn('27 500'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('27.500')), findsNothing);
    await tab('Comptes');
    hidden();

    await tap(tester, find.byTooltip('Afficher les montants'));
    expect(find.text(hiddenAmount), findsNothing);
    await tab('Cashflow');
    expect(find.text(hiddenAmount), findsNothing);
    expect(figure('\u221227 500 FCFA'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('27.500')), findsWidgets);
    await tap(tester, find.byTooltip('Masquer les montants'));
    expect(figureIn('27 500'), findsNothing);

    // Shown again, then locked: hidden at the next unlock.
    await tap(tester, find.byTooltip('Afficher les montants'));
    await app.leaveFor(const Duration(minutes: 5));
    await tap(tester, find.byIcon(Icons.lock_outline));
    expect(find.byTooltip('Afficher les montants'), findsOneWidget);
    expect(figureIn('27 500'), findsNothing);
    handle.dispose();
  });

  testWidgets('a long press and a slide move a category', (tester) async {
    final app = await TestApp.start(tester);
    Future<List<String>> names() => app.run(
      () async => [
        for (final c in await CategoryRepository(app.db).watchAll().first)
          if (c.kind == CategoryKind.expense) c.name,
      ],
    );
    final before = await names();
    router(tester).push<void>('/categories');
    await settle(tester);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;

    Future<void> slide(String name, Offset by, {bool hold = true}) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.text(name)),
      );
      await tester.pump(Duration(milliseconds: hold ? 700 : 20));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(by / 10);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await finger.up();
      await settle(tester);
    }

    await slide(before[0], const Offset(0, 130));
    final after = await names();
    expect(after.indexOf(before[0]), 2);
    expect(after.toSet(), before.toSet());
    expect(top(after[0]), lessThan(top(after[1])));
    expect(top(after[1]), lessThan(top(after[2])));

    // Without the long press, the page only scrolls. A touch still opens.
    await slide(after[3], const Offset(0, -60), hold: false);
    expect(await names(), after);
    await tap(tester, find.text(after[3]));
    expect(find.text('Modifier la catégorie'), findsOneWidget);
  });

  testWidgets('a category held at the edge makes a long list scroll', (
    tester,
  ) async {
    final app = await TestApp.start(tester, size: const Size(360, 480));
    Future<List<String>> names() => app.run(
      () async => [
        for (final c in await CategoryRepository(app.db).watchAll().first)
          if (c.kind == CategoryKind.expense) c.name,
      ],
    );
    final before = await names();
    router(tester).push<void>('/categories');
    await settle(tester);
    expect(find.text(before.last).hitTestable(), findsNothing);
    final start = tester.getCenter(find.text(before.first));
    final finger = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 700));
    await finger.moveTo(Offset(start.dx, 395));
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await finger.up();
    await settle(tester);
    expect((await names()).last, before.first);
  });

  testWidgets('what was being typed is still there after the settings', (
    tester,
  ) async {
    final app = await TestApp.start(tester);
    final photo = img.encodeJpg(img.Image(width: 60, height: 120));
    final entries = EntryRepository(app.db, clock: () => app.now);
    final accounts = await app.run(() => entries.watchAccountNames().first);
    // One write at a time: the open screens read again after each.
    final receipt = await app.run(() => ReceiptRepository(app.db).add(photo));
    await settle(tester);
    final entry = await app.run(
      () => entries.save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: accounts.first.id,
          amount: 27500,
          occurredOn: Day(2026, 12, 25),
        ),
        receiptId: receipt,
      ),
    );
    await settle(tester);

    Future<void> settingsAndBack() async {
      await tap(tester, settings);
      expect(find.widgetWithText(PageHeader, 'Réglages'), findsOneWidget);
      // The way back of the phone, as the owner would.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.widgetWithText(PageHeader, 'Réglages'), findsNothing);
    }

    router(tester).push<void>('/add');
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '4321');
    await settingsAndBack();
    expect(find.text('4321'), findsOneWidget);
    router(tester).pop();
    await settle(tester);

    final Review review = (
      source: EntrySource.quickList,
      text: 'Midi 2500',
      proposals: [
        (
          kind: EntryKind.expense,
          label: 'Midi',
          amount: 2500,
          day: Day(2026, 12, 25),
          categoryId: null,
          accountId: null,
        ),
      ],
    );
    unawaited(router(tester).push<void>('/review', extra: review));
    await settle(tester);
    if (find.byType(TextField).evaluate().isEmpty) {
      await tap(tester, find.byIcon(Icons.edit_outlined));
    }
    await tester.enterText(find.byType(TextField).first, '4321');
    await settingsAndBack();
    expect(find.byType(ReviewPage), findsOneWidget);
    expect(find.text('4321'), findsOneWidget);
    router(tester).go('/cashflow');
    await settle(tester);

    final PagePhoto page = (jpeg: photo);
    unawaited(router(tester).push<void>('/crop', extra: page));
    await settle(tester);
    await settingsAndBack();
    expect(find.byType(CropPage), findsOneWidget);
    router(tester).go('/cashflow');
    await settle(tester);

    // The whole photo is opened without an address.
    router(tester).push<void>('/entry?id=$entry');
    await settle(tester);
    for (var i = 0; i < 50 && find.byType(Image).evaluate().isEmpty; i++) {
      await settle(tester);
    }
    await tester.ensureVisible(find.byType(Image));
    await tap(tester, find.byType(Image));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await settingsAndBack();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('touching beside a text field closes the keyboard', (
    tester,
  ) async {
    await TestApp.start(tester);
    final keyboard = tester.testTextInput;

    router(tester).push<void>('/add');
    await settle(tester);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, '4321');
    expect(keyboard.isVisible, isTrue);
    await tap(tester, find.byType(TextField).at(1));
    expect(keyboard.isVisible, isTrue, reason: 'another field');
    await tap(tester, find.widgetWithText(PageHeader, 'Ajouter'));
    expect(keyboard.isVisible, isFalse);
    expect(find.text('4321'), findsOneWidget);
    // A button works at the first touch.
    await tester.showKeyboard(find.byType(TextField).first);
    await tap(tester, find.text('Enregistrer'));
    expect(find.text('4321'), findsNothing);

    // In a panel, which stays open.
    router(tester).push<void>('/categories');
    await settle(tester);
    await tap(tester, find.text('Nouvelle catégorie'));
    expect(keyboard.isVisible, isTrue);
    await tap(tester, find.text('Nouvelle catégorie').last);
    expect(keyboard.isVisible, isFalse);
    expect(find.text('Annuler'), findsOneWidget);
  });
}
