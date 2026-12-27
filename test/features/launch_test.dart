import 'dart:async';

import 'package:calpay/app/app.dart';
import 'package:calpay/app/launch_animation.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/db/open.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The screen after the animation does not matter here: a lost key shows one
  // without needing a database.
  Future<Completer<AppDatabase>> start(WidgetTester tester) async {
    final animation = await tester.runAsync(loadLaunchAnimation);
    expect(animation, isNotNull);
    expect(animation!.warnings, isEmpty);
    final opening = Completer<AppDatabase>();
    await tester.pumpWidget(
      AppStart(animation: animation, open: () => opening.future),
    );
    return opening;
  }

  final logo = find.byType(LaunchAnimation);

  testWidgets('the logo plays under a second, then the app shows', (
    tester,
  ) async {
    (await start(tester)).completeError(const DatabaseKeyLost());
    await tester.pump(const Duration(seconds: 1)); // no real screen in tests
    await tester.pump(const Duration(milliseconds: 700));
    expect(logo, findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 10));
    // Both at once: the app is ready before the logo fades, never a gap.
    expect(logo, findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('a touch skips it, and the logo waits for the data', (
    tester,
  ) async {
    final opening = await start(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(20, 20));
    await tester.pump(const Duration(seconds: 3));
    expect(logo, findsOneWidget);
    opening.completeError(const DatabaseKeyLost());
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
  });
}
