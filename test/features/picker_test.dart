import 'package:calpay/app/widgets.dart';
import 'package:calpay/core/data/entry_repository.dart' show NamedItem;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Finder labeled(String label) =>
      find.byWidgetPredicate((w) => w is Labeled && w.label == label);
  Finder picker(String label) =>
      find.descendant(of: labeled(label), matching: find.byType(Picker));
  final menu = find.byWidgetPredicate(
    (w) => w is TapRegion && w.consumeOutsideTaps,
  );
  // What a screen reader says of the closed menu.
  String said(WidgetTester tester, String label) {
    final node = tester.getSemantics(labeled(label)).getSemanticsData();
    expect(node.label, startsWith(label));
    expect(node.hasAction(SemanticsAction.tap), isTrue);
    return node.label;
  }

  // The choices of the open menu, found the way a screen reader finds them.
  List<SemanticsData> nodes(WidgetTester tester) {
    final all = <SemanticsData>[];
    bool visit(SemanticsNode n) {
      if (!n.isMergedIntoParent) all.add(n.getSemanticsData());
      n.visitChildren(visit);
      return true;
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    return all;
  }

  testWidgets('back closes the menu, not the form', (tester) async {
    final handle = tester.ensureSemantics();
    await TestApp.start(tester);
    await tap(tester, find.byIcon(Icons.add));
    await tester.enterText(find.byType(TextField).first, '1250');
    await settle(tester);
    final before = said(tester, 'Compte');
    await tap(tester, picker('Compte'));
    // Nothing covers the menu: the keyboard has left.
    expect(tester.testTextInput.isVisible, isFalse);
    expect(menu, findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(menu, findsNothing);
    expect(find.text('1250'), findsOneWidget);
    expect(said(tester, 'Compte'), before);

    // It opens again, and a tap beside it closes it too.
    await tap(tester, picker('Compte'));
    // Not even on "Save", which must wait for a second tap.
    await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
    await settle(tester);
    expect(menu, findsNothing);
    expect(find.text('1250'), findsOneWidget);
    // Then back leaves the form as usual.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('1250'), findsNothing);
    handle.dispose();
  });

  testWidgets('a screen reader finds each choice', (tester) async {
    final handle = tester.ensureSemantics();
    await TestApp.start(tester);
    await tap(tester, find.byIcon(Icons.add));
    await tap(tester, picker('Catégorie'));
    final all = nodes(tester);
    final food = all.where((n) => n.label == 'Alimentation').single;
    expect(food.hasAction(SemanticsAction.tap), isTrue);
    expect(all.where((n) => n.label == 'Transport'), hasLength(1));
    // Android ties the menu to its field: with the field hidden, for example by
    // BlockSemantics, no choice was read on a real screen.
    expect(all.where((n) => n.label.startsWith('Catégorie')), isNotEmpty);
    // The area around the menu has no name to read: it must not be a stop.
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tap(tester, find.text('Alimentation').last);
    expect(said(tester, 'Catégorie'), 'Catégorie\nAlimentation');
    expect(nodes(tester).any((n) => n.label.contains('Montant')), isTrue);
    handle.dispose();
  });

  testWidgets('a value changed by the page is shown, not picked', (
    tester,
  ) async {
    final picked = <String>[];
    Future<void> show(List<NamedItem> items, String? selected) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Picker(items: items, selected: selected, onPick: picked.add),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const a = (id: 'a', name: 'Un'), b = (id: 'b', name: 'Deux');
    await show([a, b], 'a');
    await show([a, b], 'b');
    expect(find.text('Deux'), findsOneWidget);
    await show([a], 'b'); // gone from the list
    expect(find.text('Deux'), findsNothing);
    await show([(id: 'a', name: 'Uno')], 'a'); // renamed
    expect(find.text('Uno'), findsOneWidget);
    expect(picked, isEmpty);
  });

  testWidgets('locking takes the open menu away', (tester) async {
    final app = await TestApp.start(tester);
    await tap(tester, find.byIcon(Icons.add));
    await tap(tester, picker('Compte'));
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(menu, findsNothing);
    expect(find.byType(Picker), findsNothing);
  });

  for (final (language, label) in [('fr', 'Catégorie'), ('en', 'Category')]) {
    testWidgets('fits a small phone with large text: $language', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await TestApp.start(tester, language: language);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      await settle(tester);
      await tap(tester, find.byIcon(Icons.add));
      await tester.ensureVisible(picker(label));
      await settle(tester);
      await tap(tester, picker(label));
      final rect = tester.getRect(menu);
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(640));
      for (final p in tester.renderObjectList<RenderParagraph>(
        find.descendant(of: menu, matching: find.byType(RichText)),
      )) {
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }
}
