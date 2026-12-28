// Not a test: the real app in debug mode without the invented accounts, as on a
// new phone. Never install it on the owner's phone. Start it with
//   flutter run -t integration_test/empty.dart
import 'package:calpay/app/app.dart';
import 'package:calpay/core/data/starter_data.dart';
import 'package:calpay/core/db/open.dart';
import 'package:calpay/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AppStart(
      open: () async => openAppDatabase(
        await phoneDataFile(),
        onFirstOpen: (db) => addStarterData(
          db,
          lookupAppLocalizations(const Locale('fr')),
          sampleAccounts: false,
        ),
      ),
    ),
  );
}
