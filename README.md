<div align="center">

<img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" alt="Calpay icon: a wallet in the shape of a C">

# Calpay

A personal finance app for Android. Note an expense in seconds, see where the money went, and plan what comes next. Your data stays on your phone, encrypted.

</div>

## Screenshots

| Quick add, without unlocking | Cashflow | Accounts |
|:---:|:---:|:---:|
| <img src="docs/images/screens/quick-add.png" width="250" alt="Quick add: 4,500 FCFA for a taxi, with a keypad, accounts and categories"> | <img src="docs/images/screens/cashflow.png" width="250" alt="Cashflow of the month: money in, money out, and spending by category"> | <img src="docs/images/screens/accounts.png" width="250" alt="Accounts: the total available, then cash, mobile money and bank balances"> |
| **Budgets and goals** | **Assistant** | **Check before saving** |
| <img src="docs/images/screens/plan.png" width="250" alt="Plan: upcoming payments, budgets and a savings goal"> | <img src="docs/images/screens/assistant.png" width="250" alt="Assistant: a question about food spending, answered with the figure calculated by the app"> | <img src="docs/images/screens/review.png" width="250" alt="Review: three expenses found in a typed list, ready to correct or save"> |

All the data shown is invented, and the assistant's answers are sample ones.

## What it does

- **Quick add.** An amount and Save, without unlocking the app. The category and a note are optional.
- **Cashflow.** Money in, money out and the net by day, week, month or year, with spending sorted by category.
- **Accounts.** Cash, mobile money, bank, and crypto valued by hand, with transfers and their fees.
- **Budgets.** A limit per category, from a week to a year, with a warning at 80% and at 100%. What was already paid before the period can be counted in it.
- **Recurring entries.** Rent, salary or subscriptions, with a reminder before they are due.
- **Savings goals.** A target, a date, and how much to set aside each month.
- **Receipts.** Take a photo, and AI prepares the entry.
- **Quick list.** Type "Lunch 2500, taxi 1500", and AI prepares the entries.
- **Assistant.** Ask about your own money. The figures are calculated by the app, not by the AI.

AI never saves anything by itself: you check each entry first. Without AI, everything else works.

The app is in French and English. Amounts are in CFA francs (FCFA).

## Privacy

- **There is no Calpay server.** Entries and receipt photos are kept in an encrypted database on the phone. The app has no ads and no analytics.
- **Locked with your fingerprint, face or phone PIN.** You choose how soon it locks. Amounts on Cashflow and Accounts stay hidden until you touch the eye.
- **Backups are encrypted with your own password.** Save them to a file, or automatically to your own Google Drive every day, week or month.
- **No account is needed.** Google is asked only if you turn on automatic backups to your Drive. Only those, AI and the look for a new version need the internet.
- **Updates.** On Android, Settings asks GitHub for the number of the last version. Nothing about you is sent.
- **AI is off until you agree.** It then sends Google the receipt photo or the text you typed, the names of your categories, accounts and goals, and the totals your question needs. It never sends your full history. **On the free Gemini plan, Google can use this content and people may read it.**

## Built with

[Flutter](https://flutter.dev), [Riverpod](https://riverpod.dev), [GoRouter](https://pub.dev/packages/go_router), [Drift](https://drift.simonbinder.eu) on SQLite with [SQLite3 Multiple Ciphers](https://utelle.github.io/SQLite3MultipleCiphers/), and Gemini through [Firebase AI Logic](https://firebase.google.com/docs/ai-logic).

## Build it

The tests need only Flutter 3.44 or later:

```bash
git clone https://github.com/papabaab/calpay.git
cd calpay
flutter pub get
flutter test
```

The app runs without any setup: `flutter run`. AI and automatic backups need **your own Firebase project**, because the one named in the code accepts only builds signed by its owner.

1. Choose your own app ID in `android/app/build.gradle.kts`. Debug builds add `.debug` to it.
2. In Firebase, add that Android app with the SHA-1 of your signing key.
3. Put your project's values in `lib/core/firebase.dart`, and your web client ID in `lib/features/access/google.dart`.
4. For AI, also turn on Firebase AI Logic and App Check. For automatic backups, turn on the Google Drive API.

The iPhone version has neither AI nor automatic backups yet. To run it, put your own app ID in `ios/Runner.xcodeproj`, and `DEVELOPMENT_TEAM = <your Apple team>` in a new file, `ios/Flutter/Team.xcconfig`. Git ignores it.

A release build also needs a signing key. `tool/create_signing_key.sh` creates one outside the repository.

Each push to `main` is tested by GitHub, which then publishes the signed APK when the version in `pubspec.yaml` is new. For your own copy, change the address in `lib/features/settings/update.dart`, the repository in `tool/send_key_to_github.sh` and the certificate in `.github/workflows/release.yml`, then run that script once.

To draw the screenshots again after a change: `flutter test tool/screenshots_test.dart`.

## Status

Version 0.1.0, made for its owner's daily use. It runs on Android, and on iPhone without AI nor automatic backups. It is not on any store: the Android versions are in the [releases](https://github.com/papabaab/calpay/releases).

- [Architecture](docs/architecture.md): how it is built, and why
- [Task list](docs/tasks.md): what was done, and how it was checked

There is no licence yet, so all rights are reserved: you can read the code, but not reuse it.
