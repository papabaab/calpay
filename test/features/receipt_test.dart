import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:calpay/core/ai/gateway.dart';
import 'package:calpay/core/data/entry_repository.dart';
import 'package:calpay/core/data/owner_repository.dart';
import 'package:calpay/core/data/receipt_repository.dart';
import 'package:calpay/core/db/database.dart';
import 'package:calpay/core/money/money.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/receipts/photo.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show ImageSource;

import 'helpers.dart';

/// Held sideways, with the place and the phone hidden inside, as a camera
/// does. Red on the left and blue on the right once upright.
final fromCamera = () {
  final photo = img.Image(width: 60, height: 120);
  for (final p in photo) {
    p.setRgb(p.y < 60 ? 0 : 255, 0, p.y < 60 ? 255 : 0);
  }
  photo.exif.imageIfd
    ..make = 'SecretPhone'
    ..orientation = 6;
  photo.exif.gpsIfd.setGpsLocation(latitude: 14.6937, longitude: -17.4441);
  return img.encodeJpg(photo);
}();

/// Nothing but what draws the picture.
void expectNothingHidden(Uint8List photo) {
  final text = latin1.decode(photo);
  expect(text, isNot(contains('Exif')));
  expect(text, isNot(contains('SecretPhone')));
  expect(img.decodeJpgExif(photo)?.isEmpty ?? true, isTrue);
  // The parts of the file, up to the picture itself.
  for (var i = 2; photo[i + 1] != 0xda;) {
    expect(photo[i], 0xff);
    final marker = photo[i + 1];
    // Of the free parts, only the one that says "JFIF".
    expect(marker == 0xfe || (marker > 0xe0 && marker <= 0xef), isFalse);
    i += 2 + (photo[i + 2] << 8) + photo[i + 3];
  }
}

void main() {
  final answer = {
    'isReceipt': true,
    'merchant': 'Auchan Mermoz',
    'date': '2026-12-24',
    'currency': 'XOF',
    'total': '11400',
    'category': 'Alimentation',
    'items': [
      {'amount': '8900', 'category': 'Alimentation'},
      {'amount': '2500', 'category': 'Maison'},
    ],
  };
  final save = find.widgetWithText(FilledButton, 'Enregistrer la dépense');
  final photoShown = find.byType(ReceiptPhoto);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Pictures are opened and prepared outside the test, in their own time.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(finder, findsWidgets);
  }

  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<FilledButton>(button).onPressed != null;

  Future<TestApp> start(
    WidgetTester tester,
    Object aiAnswer, {
    bool ai = true,
    String language = 'fr',
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    final app = await TestApp.start(
      tester,
      language: language,
      textScale: textScale,
      size: size,
    );
    if (ai) await app.run(() => OwnerRepository(app.db).setAi(true));
    app
      ..aiAnswer = aiAnswer is Map ? jsonEncode(aiAnswer) : aiAnswer
      ..pickPhoto = (_) async => fromCamera;
    return app;
  }

  /// From the add screen to the crop page.
  Future<void> pick(WidgetTester tester, {String choice = 'galerie'}) async {
    await tap(tester, find.byIcon(Icons.add));
    await tap(tester, find.byIcon(Icons.photo_camera_outlined));
    await tap(
      tester,
      find.text(
        choice == 'galerie' ? 'Choisir une photo' : 'Prendre une photo',
      ),
    );
  }

  Future<TestApp> receipt(
    WidgetTester tester,
    Object aiAnswer, {
    bool ai = true,
  }) async {
    final app = await start(tester, aiAnswer, ai: ai);
    await pick(tester);
    await waitFor(tester, find.byType(RawImage));
    await tap(tester, find.text('Utiliser cette photo'));
    await waitFor(tester, save);
    return app;
  }

  Future<List<Receipt>> receipts(TestApp app) =>
      app.run(() => app.db.select(app.db.receipts).get());

  testWidgets('the picture is upright, small and hides nothing', (
    tester,
  ) async {
    final hidden = img.decodeJpgExif(fromCamera)!;
    expect(hidden.gpsIfd.gpsLatitude, closeTo(14.69, 0.01)); // really there
    expect(latin1.decode(fromCamera), contains('SecretPhone'));

    await tester.runAsync(() async {
      final photo = await decodePhoto(fromCamera);
      expect((photo.width, photo.height), (120, 60));
      final whole = await cutPhoto(photo, const Rect.fromLTRB(0, 0, 1, 1));
      expectNothingHidden(whole);
      final drawn = img.decodeJpg(whole)!;
      expect((drawn.width, drawn.height), (120, 60));
      expect(drawn.getPixel(10, 30).r, greaterThan(200));
      expect(drawn.getPixel(110, 30).b, greaterThan(200));

      final right = img.decodeJpg(
        await cutPhoto(photo, const Rect.fromLTRB(0.5, 0, 1, 0.5)),
      )!;
      expect((right.width, right.height), (60, 30));
      expect(right.getPixel(5, 15).b, greaterThan(200));

      // A long receipt keeps its width: the surface is what counts.
      final long = img.encodeJpg(img.Image(width: 1000, height: 8000));
      final cut = img.decodeJpg(
        await cutPhoto(
          await decodePhoto(long),
          const Rect.fromLTRB(0, 0, 1, 1),
        ),
      )!;
      expect(cut.width * cut.height, closeTo(2e6, 1e4));
      expect(cut.width, 500);
      await expectLater(
        decodePhoto(Uint8List.fromList([1, 2, 3])),
        throwsA(anything),
      );
    });
  });

  testWidgets('a receipt becomes an expense once saved, and not before', (
    tester,
  ) async {
    final app = await receipt(tester, answer);
    expect(find.text('Vérifier le reçu'), findsOneWidget);
    expect(find.textContaining('Aucune dépense n’est enregistrée'), findsOne);
    expect(photoShown, findsOneWidget);
    expect(find.text('Auchan Mermoz'), findsOneWidget);
    expect(find.text('Alimentation'), findsOneWidget);
    expect(find.text('Maison'), findsOneWidget);
    expect(await app.savedEntries(), 0);
    final waiting = (await receipts(app)).single;
    expect((waiting.status, waiting.entryId), (ReceiptStatus.ready, null));

    final sent = app.sentToAi.single;
    expectNothingHidden(sent.photo!);
    expect(jsonDecode(sent.content), {
      'categories': isNot(contains('À classer')),
    });

    await tap(tester, save);
    expect(find.text('Écriture enregistrée'), findsOneWidget);
    final entry = (await app.run(
      () => app.db.select(app.db.entries).get(),
    )).single;
    expect(
      (entry.amount, entry.occurredOn, entry.merchant, entry.source),
      (11400, '2026-12-24', 'Auchan Mermoz', EntrySource.receipt),
    );
    final parts = await app.run(() => app.db.select(app.db.entrySplits).get());
    expect(parts.map((p) => p.amount), unorderedEquals([8900, 2500]));
    final kept = (await receipts(app)).single;
    expect((kept.status, kept.entryId), (ReceiptStatus.applied, entry.id));
    expect((kept.id, kept.draftJson), (waiting.id, null));
    expect(kept.image, sent.photo); // the same picture, nothing hidden
  });

  testWidgets('only the chosen part is sent', (tester) async {
    final app = await start(tester, answer);
    await pick(tester);
    await waitFor(tester, find.byType(RawImage));
    final size = tester.getSize(find.byType(RawImage));
    for (final (corner, by) in [
      (Alignment.topLeft, Offset(size.width / 2, 0)),
      (Alignment.bottomRight, const Offset(300, -1000)), // stops at the edge
    ]) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey(corner))),
      );
      await gesture.moveBy(const Offset(20, 0)); // taken as the start
      await gesture.moveBy(by);
      await gesture.up();
      await tester.pump();
    }
    await tap(tester, find.text('Utiliser cette photo'));
    await waitFor(tester, save);
    final sent = img.decodeJpg(app.sentToAi.single.photo!)!;
    expect(sent.width, inInclusiveRange(48, 66));
    expect(sent.height, 6); // a tenth at least
    expect(sent.getPixel(sent.width - 4, 3).b, greaterThan(200));
  });

  testWidgets('what was not read is asked, never guessed', (tester) async {
    final app = await receipt(tester, {
      ...answer,
      'total': null,
      'date': '2026-13-45',
    });
    expect(find.textContaining('Montant non lu'), findsOneWidget);
    expect(find.textContaining('Date non lue'), findsOneWidget);
    expect(find.text('Aujourd’hui'), findsNothing);
    expect(enabled(tester, save), isFalse);
    await tester.enterText(find.byType(TextField).first, '11400');
    await settle(tester);
    expect(enabled(tester, save), isFalse); // still no day
    expect(await app.savedEntries(), 0);
  });

  testWidgets('without a usable answer, the expense is typed by hand', (
    tester,
  ) async {
    final app = await receipt(tester, answer, ai: false);
    expect(find.textContaining('désactivée'), findsOneWidget);
    expect(app.sentToAi, isEmpty);
    await app.run(() => OwnerRepository(app.db).setAi(true));
    for (final (problem, text) in [
      (AiProblem.offline, 'Pas de connexion'),
      (AiProblem.quota, 'demandes gratuites'),
      ('{"isReceipt": false}', 'pas pu lire ce reçu'),
      (StateError('unexpected'), 'ne répond pas pour le moment'),
    ]) {
      app.aiAnswer = problem;
      await tap(tester, find.text('Réessayer'));
      await waitFor(tester, find.textContaining(text));
      expect(photoShown, findsOneWidget);
    }
    await tester.enterText(find.byType(TextField).first, '700');
    await settle(tester);
    await tap(tester, save);
    expect(await app.savedEntries(), 1);
    expect((await receipts(app)).single.image, isNotNull);
  });

  testWidgets('what is typed stays when a new try does not read it', (
    tester,
  ) async {
    final app = await receipt(tester, AiProblem.offline);
    await tester.enterText(find.byType(TextField).first, '700');
    await settle(tester);
    app.aiAnswer = jsonEncode({...answer, 'total': null, 'items': <Object>[]});
    await tap(tester, find.text('Réessayer'));
    await waitFor(tester, find.text('Auchan Mermoz'));
    expect(find.text('700'), findsOneWidget);
    await tap(tester, save);
    expect(await app.savedEntries(), 1);
  });

  testWidgets('euros take the last rate, and the source stays', (tester) async {
    final app = await start(tester, {
      ...answer,
      'currency': 'EUR',
      'total': '13.50',
    });
    await app.run(() async {
      await EntryRepository(app.db).save(
        EntryDraft(
          kind: EntryKind.expense,
          accountId: (await app.db.select(app.db.accounts).get()).first.id,
          amount: 6560,
          occurredOn: Day.of(app.now),
          foreign: (
            currency: Currency.eur,
            amount: 1000,
            rateMicros: 655957000,
          ),
        ),
      );
    });
    await pick(tester);
    await waitFor(tester, find.byType(RawImage));
    await tap(tester, find.text('Utiliser cette photo'));
    await waitFor(tester, save);
    expect(find.text('655,957'), findsOneWidget);
    expect(figure('8 855'), findsOneWidget);
    await tap(tester, save);
    Future<Entry> saved() => app.run(
      () => (app.db.select(
        app.db.entries,
      )..where((e) => e.merchant.equals('Auchan Mermoz'))).getSingle(),
    );
    final entry = await saved();
    expect((entry.amount, entry.originalAmount), (8855, 1350));

    unawaited(
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).push('/entry?id=${entry.id}'),
    );
    await waitFor(tester, photoShown);
    await tap(tester, find.widgetWithText(FilledButton, 'Enregistrer'));
    expect((await saved()).source, EntrySource.receipt);
    expect((await receipts(app)).single.image, isNotNull);
  });

  testWidgets('a late answer does not replace what is typed', (tester) async {
    final app = await start(tester, answer);
    final late = Completer<void>();
    app.beforeAiAnswer = () => late.future;
    await pick(tester);
    await waitFor(tester, find.byType(RawImage));
    await tap(tester, find.text('Utiliser cette photo'));
    await waitFor(tester, find.text('Remplir à la main'));
    await tap(tester, find.text('Remplir à la main'));
    await tester.enterText(find.byType(TextField).first, '700');
    late.complete();
    await settle(tester);
    expect(find.text('700'), findsOneWidget);
    expect(find.text('Auchan Mermoz'), findsNothing);
    await tap(tester, save);
    expect(await app.savedEntries(), 1);
  });

  testWidgets('a minute in the camera does not lock the app', (tester) async {
    final app = await start(tester, answer);
    final taken = Completer<Uint8List?>();
    final asked = <ImageSource>[];
    app.pickPhoto = (from) {
      asked.add(from);
      return taken.future;
    };
    await pick(tester, choice: 'camera');
    expect(asked, [ImageSource.camera]);
    await app.leaveFor(
      const Duration(minutes: 10),
      beforeReturn: () async {
        taken.complete(fromCamera);
        await tester.idle();
      },
    );
    await waitFor(tester, find.byType(RawImage));
    expect(find.text('Recadrer'), findsOneWidget);
    // Elsewhere for that long, the app locks. Not chosen yet, the photo goes.
    await app.leaveFor(const Duration(minutes: 2));
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    expect(await receipts(app), isEmpty);
  });

  testWidgets('no photo, or a broken one, changes nothing', (tester) async {
    final app = await start(tester, answer);
    app.pickPhoto = (_) async => null;
    await pick(tester);
    expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);

    app.pickPhoto = (_) async => throw StateError('no camera');
    await tap(tester, find.byIcon(Icons.photo_camera_outlined));
    await tap(tester, find.text('Prendre une photo'));
    expect(find.textContaining('n’a pas pu être récupérée'), findsOneWidget);

    app.pickPhoto = (_) async => Uint8List.fromList([1, 2, 3]);
    await tap(tester, find.byIcon(Icons.photo_camera_outlined));
    await tap(tester, find.text('Choisir une photo'));
    await waitFor(tester, find.textContaining('ne peut pas être ouverte'));
    expect(
      enabled(
        tester,
        find.widgetWithText(FilledButton, 'Utiliser cette photo'),
      ),
      isFalse,
    );
    expect(app.sentToAi, isEmpty);
  });

  testWidgets('a photo is erased for good, and its expense stays', (
    tester,
  ) async {
    final app = await receipt(tester, answer);
    await tap(tester, save);
    await tap(tester, find.text('Cashflow').last);
    final id = (await receipts(app)).single.entryId!;
    unawaited(
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).push('/entry?id=$id'),
    );
    await waitFor(tester, photoShown);
    await tap(tester, find.text('Supprimer la photo'));
    expect(find.text('Supprimer la photo du reçu ?'), findsOneWidget);
    await tap(tester, find.text('Annuler'));
    expect((await receipts(app)).single.image, isNotNull);
    await tap(tester, find.text('Supprimer la photo'));
    await tap(tester, find.widgetWithText(FilledButton, 'Supprimer la photo'));
    expect(photoShown, findsNothing);
    final left = (await receipts(app)).single;
    expect((left.image, left.draftJson, left.entryId), (null, null, null));
    expect(left.deletedAt, isNotNull);
    expect(await app.savedEntries(), 1);
  });

  testWidgets('the photo of a deleted expense goes at the next unlock', (
    tester,
  ) async {
    final app = await receipt(tester, answer);
    await tap(tester, save);
    final entries = EntryRepository(app.db);
    final id = (await receipts(app)).single.entryId!;
    await app.run(() => entries.delete(id));
    expect((await receipts(app)).single.image, isNotNull); // can be undone
    await app.leaveFor(const Duration(minutes: 2));
    await tester.tap(find.byIcon(Icons.lock_outline));
    await settle(tester);
    expect((await receipts(app)).single.image, isNull);
  });

  testWidgets('a refused expense leaves its receipt waiting', (tester) async {
    final app = await start(tester, answer);
    final id = await app.run(() => ReceiptRepository(app.db).add(fromCamera));
    await settle(tester);
    final refused = await app.run(() async {
      final account = (await app.db.select(app.db.accounts).get()).first.id;
      try {
        await EntryRepository(app.db).save(
          EntryDraft(
            kind: EntryKind.expense,
            accountId: account,
            amount: 100,
            occurredOn: Day.of(app.now),
            splits: const [(categoryId: 'unknown', amount: 100)],
          ),
          receiptId: id,
        );
        return false;
      } catch (_) {
        return true;
      }
    });
    expect(refused, isTrue);
    expect(await app.savedEntries(), 0);
    final left = (await receipts(app)).single;
    expect((left.status, left.entryId), (ReceiptStatus.queued, null));
  });

  for (final language in ['fr', 'en']) {
    testWidgets('fits a small phone with large text: $language', (
      tester,
    ) async {
      await start(
        tester,
        {
          ...answer,
          'total': '11401',
          'date': null,
          'items': [
            {'amount': '8900', 'category': 'Transport'},
            {'amount': '2500', 'category': null},
          ],
        },
        language: language,
        textScale: 2,
        size: const Size(320, 640),
      );
      final t = lookupAppLocalizations(Locale(language));
      await tap(tester, find.byIcon(Icons.add));
      await tap(tester, find.byIcon(Icons.photo_camera_outlined));
      await tap(tester, find.text(t.takePhoto));
      await waitFor(tester, find.byType(RawImage));
      await tap(tester, find.text(t.cropDone));
      await waitFor(tester, find.text(t.receiptNoSplit));
      await tap(tester, photoShown);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tap(tester, find.byTooltip(t.back).last);
      expect(tester.takeException(), isNull);
    });
  }
}
