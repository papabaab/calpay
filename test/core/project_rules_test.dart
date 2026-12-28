import 'dart:convert';
import 'dart:io';

import 'package:calpay/core/money/format.dart';
import 'package:calpay/core/money/period.dart';
import 'package:calpay/features/settings/update.dart' show appVersion;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Iterable<File> _dart(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  test('every text exists in both languages, with the same placeholders', () {
    Map<String, String> read(String l) => {
      for (final e
          in (jsonDecode(File('lib/l10n/app_$l.arb').readAsStringSync()) as Map)
              .entries)
        if (!(e.key as String).startsWith('@'))
          e.key as String: (RegExp(
            r'(?<!\w)\{\w+', // not the choices of a plural, as in other{...}
          ).allMatches(e.value as String).map((m) => m[0]!).toList()..sort()).join(),
    };
    expect(read('en'), read('fr'));
  });

  test('the version in Settings is the one that is built', () {
    final built = RegExp(
      r'^version: (.+)\+(\d+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(appVersion, '${built[1]} (${built[2]})');
  });

  test('amounts and months in both languages', () async {
    await initializeDateFormatting();
    String plain(String s) => s.replaceAll('\u00a0', ' ');
    expect(plain(formatFcfa(2500, 'fr')), '2 500 FCFA');
    expect(plain(formatFcfa(2500, 'en')), '2,500 FCFA');
    expect(plain(formatFcfa(1234567, 'fr')), '1 234 567 FCFA');
    expect(plain(formatSigned(211500, 'fr')), '+211 500');
    expect(plain(formatSigned(-2500, 'fr')), '\u22122 500');
    expect(formatSigned(0, 'fr'), '0');
    expect(formatMonth(Day(2026, 12, 1), 'fr'), 'Décembre 2026');
    expect(formatMonth(Day(2026, 12, 1), 'en'), 'December 2026');
  });

  test('no screen touches the database directly, except Backup', () {
    for (final f in _dart('lib/features')) {
      if (f.path.contains('features/backup/')) continue;
      expect(
        RegExp(
          r'core/db/|package:drift|package:sqlite3',
        ).hasMatch(f.readAsStringSync()),
        isFalse,
        reason: '${f.path} must go through a repository',
      );
    }
  });

  // Together with the content of these files, this is what guarantees that no
  // amount, account or note leaves the phone unseen. The Drive only gets a file
  // already locked with the owner's password.
  // The look for an update only reads the number of the last release.
  test('only these files reach the internet', () {
    List<String> users(String pattern) => [
      for (final f in _dart('lib'))
        if (RegExp(pattern).hasMatch(f.readAsStringSync())) f.path,
    ]..sort();
    expect(users('package:(firebase|google|cloud|http)|HttpClient|dart:html'), [
      'lib/core/ai/gateway.dart',
      'lib/core/firebase.dart',
      'lib/features/access/google.dart',
      'lib/features/backup/drive.dart',
      'lib/features/settings/update.dart',
    ]);
    expect(users('package:firebase_(ai|app_check)'), [
      'lib/core/ai/gateway.dart',
    ]);
    expect(users('package:google_sign_in|firebase_auth'), [
      'lib/features/access/google.dart',
    ]);
    // The way out of the gateway, without the owner's agreement.
    expect(users('sendToGoogle|aiSendProvider'), [
      'lib/core/ai/gateway.dart',
      'lib/core/data/providers.dart',
    ]);
    expect(users('gemini-'), ['lib/core/ai/gateway.dart']);
  });

  test('questions come in a bottom panel, never in a centred alert', () {
    for (final f in _dart('lib')) {
      expect(
        RegExp(
          r'AlertDialog|SimpleDialog|showDialog|showDatePicker|showGeneralDialog',
        ).hasMatch(f.readAsStringSync()),
        isFalse,
        reason: '${f.path} must use showSheet',
      );
    }
  });

  test('nothing is printed to the logs', () {
    for (final f in _dart('lib')) {
      expect(
        RegExp(r'\b(print|debugPrint|log)\(').hasMatch(f.readAsStringSync()),
        isFalse,
        reason: f.path,
      );
    }
  });
}
