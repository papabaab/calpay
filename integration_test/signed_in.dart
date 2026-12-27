// Not a test: the real app with invented Google accounts, for the emulator,
// which has none. Never install it on the owner's phone. Build with
//   flutter build apk --debug -t integration_test/signed_in.dart
// and --dart-define=EMPTY=true to start without accounts, as a new phone.
// Each sign-in answers with the next account of the list. Internet and the
// sign-out are the real ones.
import 'package:calpay/app/app.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/features/access/google.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

final _answers = ['one', 'two', 'one', 'two', 'two'];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AppStart(
      open: const bool.fromEnvironment('EMPTY')
          ? () async => openAppDatabase(
              await phoneDataFile(),
              onFirstOpen: (db) => addStarterData(
                db,
                lookupAppLocalizations(const Locale('fr')),
                sampleAccounts: false,
              ),
            )
          : openPhoneDatabase,
      google: (
        ask: () async {
          if (!await phoneGoogle.online()) throw SignInProblem.offline;
          final name = _answers.length > 1
              ? _answers.removeAt(0)
              : _answers.first;
          return (id: 'trial-$name', email: '$name@example.com');
        },
        leave: phoneGoogle.leave,
        online: phoneGoogle.online,
      ),
    ),
  );
}
