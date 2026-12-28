import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart' show LottieComposition;
import 'package:path_provider/path_provider.dart';

import '../core/data/owner_repository.dart';
import '../core/data/providers.dart';
import '../core/data/recurring_repository.dart';
import '../core/data/starter_data.dart';
import '../core/db/database.dart';
import '../core/db/open.dart';
import '../l10n/app_localizations.dart';
import '../features/access/google.dart';
import '../features/access/lock.dart';
import '../features/access/setup.dart';
import '../features/backup/auto.dart';
import '../features/backup/backup.dart';
import '../features/backup/backup_section.dart';
import '../features/backup/erase.dart';
import '../features/plan/plan_page.dart';
import '../features/plan/reminders.dart';
import '../features/receipts/queue.dart';
import '../features/settings/language.dart';
import 'launch_animation.dart';
import 'router.dart';
import 'theme.dart';

Future<File> phoneDataFile() async =>
    File('${(await getApplicationSupportDirectory()).path}/calpay.db');

Future<AppDatabase> openPhoneDatabase() async {
  final file = await phoneDataFile();
  // Left behind if the app was stopped during a backup or a restore.
  await cleanBackupFiles(file.parent);
  await cleanAutoBackup(file);
  await cleanPickedFiles(await pickedFilesFolder());
  final locale = basicLocaleListResolution(
    PlatformDispatcher.instance.locales,
    AppLocalizations.supportedLocales,
  );
  return openAppDatabase(
    file,
    onFirstOpen: (db) => addStarterData(
      db,
      lookupAppLocalizations(locale),
      sampleAccounts: !kReleaseMode,
    ),
  );
}

typedef _Opened = ({
  AppDatabase db,
  SetupStep step,
  String? language,
  int? lockDelay,
});

/// Opens the database, then shows the app, or explains why it cannot.
class AppStart extends StatefulWidget {
  const AppStart({
    super.key,
    this.animation,
    this.open = openPhoneDatabase,
    this.file = phoneDataFile,
    this.google = phoneGoogle,
    this.reminders = phoneReminders,
  });
  final LottieComposition? animation;
  final Future<AppDatabase> Function() open;
  final Future<File> Function() file;
  final Google google;
  final Reminders reminders;

  @override
  State<AppStart> createState() => _AppStartState();
}

class _AppStartState extends State<AppStart> {
  late Future<_Opened> _opening = _open();

  // The logo stays above the app until it has played and faded out.
  late bool _logoPlaying = widget.animation != null;
  late bool _logoVisible = _logoPlaying;

  // A failure can come before the screen listens. It is shown either way.
  Future<_Opened> _open() => widget.open().then((db) async {
    final owner = OwnerRepository(db);
    return (
      db: db,
      step: await owner.nextStep(),
      language: await owner.language(),
      lockDelay: await owner.lockDelay(),
    );
  })..ignore();

  /// What to say once the app is open again.
  Message? _message;

  Future<void> _putInPlace(File restored) => _reopenAfter(
    (data) => replaceData(restored, data),
    done: (t) => t.restored,
    failed: (t) => t.restoreFailed, // the previous data is still there
  );

  Future<void> _erase() =>
      _reopenAfter(eraseDatabase, failed: (t) => t.eraseFailed);

  /// Closes the app and its database, changes the file, and opens it again.
  Future<void> _reopenAfter(
    Future<void> Function(File data) change, {
    Message? done, // none when the first page says enough
    required Message failed,
  }) async {
    final before = _opening;
    final changed = Completer<void>();
    setState(() {
      _opening = changed.future.then((_) => _open())..ignore();
    });
    // The screens must stop reading before the database closes.
    await WidgetsBinding.instance.endOfFrame;
    try {
      final old = await before.then<_Opened?>((o) => o, onError: (_) => null);
      await old?.db.close();
      await change(await widget.file());
      _message = done;
    } catch (_) {
      _message = failed;
    }
    // They belong to the data that was there, and are set again at the next
    // unlock. Not awaited: the app must open again whatever happens to them.
    unawaited(widget.reminders.replace(const [], '').catchError((_) {}));
    changed.complete();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _opening,
    builder: (_, snapshot) {
      final waiting = snapshot.connectionState != ConnectionState.done;
      final ready = !waiting && !_logoPlaying;
      return Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          // Built only once the logo has stopped, so that it moves smoothly.
          ready ? _screen(snapshot) : const ColoredBox(color: Colors.white),
          if (widget.animation case final animation? when _logoVisible)
            LaunchAnimation(
              animation,
              leaving: ready,
              onPlayed: () => setState(() => _logoPlaying = false),
              onGone: () => setState(() => _logoVisible = false),
            ),
        ],
      );
    },
  );

  Widget _screen(AsyncSnapshot<_Opened> snapshot) {
    if (snapshot.data
        case (:final db, :final step, :final language, :final lockDelay)?) {
      return ProviderScope(
        key: ObjectKey(db),
        retry: (_, _) => null,
        overrides: [
          databaseProvider.overrideWithValue(db),
          setupAtStartProvider.overrideWithValue(step),
          languageAtStartProvider.overrideWithValue(language),
          lockDelayAtStartProvider.overrideWithValue(lockDelay),
          googleProvider.overrideWithValue(widget.google),
          remindersProvider.overrideWithValue(widget.reminders),
          dataFileProvider.overrideWithValue(widget.file),
          putInPlaceProvider.overrideWithValue(_putInPlace),
          eraseProvider.overrideWithValue(_erase),
        ],
        child: CalpayApp(message: _message),
      );
    }
    return ProviderScope(
      overrides: [
        dataFileProvider.overrideWithValue(widget.file),
        putInPlaceProvider.overrideWithValue(_putInPlace),
      ],
      child: MaterialApp(
        theme: appTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _CannotOpenPage(
          keyLost: snapshot.error is DatabaseKeyLost,
          onRetry: () => setState(() {
            _opening = _open();
          }),
        ),
      ),
    );
  }
}

typedef Message = String Function(AppLocalizations t);

class CalpayApp extends ConsumerStatefulWidget {
  const CalpayApp({super.key, this.message});

  /// Set when the app has just restarted after a restore or an erase.
  final Message? message;

  @override
  ConsumerState<CalpayApp> createState() => _CalpayAppState();
}

class _CalpayAppState extends ConsumerState<CalpayApp> {
  /// The phone shows the live screen in recent apps, so figures are covered as
  /// soon as the app is not in front.
  bool _covered = false;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final _gate = ValueNotifier(_readGate());
  late final _router = createRouter(_gate);
  late final _lifecycle = AppLifecycleListener(
    onInactive: () => setState(() => _covered = true),
    onResume: () {
      // The day may have changed.
      if (_gate.value == Gate.open) {
        ref.invalidate(todayProvider);
        unawaited(_createDue());
        unawaited(ref.read(receiptQueueProvider.notifier).run());
        unawaited(ref.read(autoBackupProvider.notifier).run());
      } else {
        // Once the open pages are gone: they would read the figures of the new
        // day although the app is locked.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.invalidate(todayProvider);
        });
      }
      setState(() => _covered = false);
    },
  );

  Gate _readGate() => switch (ref.read(setupProvider)) {
    SetupStep.welcome => Gate.welcome,
    SetupStep.firstAccounts => Gate.firstAccounts,
    SetupStep.done => ref.read(lockProvider) ? Gate.locked : Gate.open,
  };

  @override
  void initState() {
    super.initState();
    _lifecycle; // starts listening
    if (widget.message case final message?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final messenger = _messenger.currentState!;
        final t = AppLocalizations.of(messenger.context);
        messenger.showSnackBar(SnackBar(content: Text(message(t))));
      });
    }
    ref.listenManual(lockProvider, (_, locked) {
      // An "Undo" left on screen would still work on the locked page.
      if (locked) _messenger.currentState?.removeCurrentSnackBar();
      _gate.value = _readGate();
      if (!locked) {
        unawaited(_createDue());
        unawaited(_tellBudgets());
        unawaited(_handleReceipts());
        unawaited(ref.read(autoBackupProvider.notifier).run());
      }
    });
    ref.listenManual(setupProvider, (_, _) => _gate.value = _readGate());
    _gate.addListener(_followDueDays);
    _followDueDays();
  }

  ProviderSubscription<Object?>? _dueDays;

  /// Closed on lock, so that nothing is read then. The reminders already
  /// prepared stay.
  void _followDueDays() {
    _dueDays?.close();
    _dueDays = _gate.value != Gate.open
        ? null
        : ref.listenManual(dueDaysProvider, fireImmediately: true, (_, days) {
            if (days case AsyncData(:final value)) unawaited(_remind(value));
          });
  }

  /// Asks for the permission once there is something to remind of. Refused,
  /// the reminders wait in case the owner allows them later on the phone. What
  /// fails is tried again at the next unlock.
  Future<void> _remind(List<DueDay> days) async {
    final t = AppLocalizations.of(_messenger.currentContext!);
    final reminders = ref.read(remindersProvider);
    final owner = ref.read(ownerRepositoryProvider);
    try {
      await reminders.replace(remindersFor(days, t), t.reminders);
      if (days.isNotEmpty && await owner.mayAskForReminders()) {
        await reminders.ask();
        // An iPhone drops without a word what was prepared before its yes.
        if (mounted) _followDueDays();
      }
    } catch (_) {}
  }

  /// Never while locked. What fails is tried again at the next unlock.
  Future<void> _createDue() async {
    try {
      await ref.read(recurringRepositoryProvider).createDue();
    } catch (_) {}
  }

  /// Only at an unlock: locking has removed the "Undo" that could still bring
  /// the entry back. Then the waiting receipts are read.
  Future<void> _handleReceipts() async {
    try {
      await ref.read(receiptRepositoryProvider).eraseForgotten();
    } catch (_) {} // tried again at the next unlock
    if (mounted) await ref.read(receiptQueueProvider.notifier).run();
  }

  /// Quick add saves while locked, when no figure may be read or shown. What it
  /// did to the budgets is told here.
  Future<void> _tellBudgets() async {
    final messenger = _messenger.currentState!;
    final news = await budgetNews(
      ref.read(budgetRepositoryProvider),
      AppLocalizations.of(messenger.context),
    );
    if (news == null || !mounted || ref.read(lockProvider)) return;
    messenger.showSnackBar(
      SnackBar(content: Text(news), duration: const Duration(seconds: 8)),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    _gate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Calpay',
    locale: switch (ref.watch(languageProvider)) {
      final code? => Locale(code),
      null => null,
    },
    theme: appTheme,
    routerConfig: _router,
    scaffoldMessengerKey: _messenger,
    builder: (_, child) => Stack(
      children: [
        // Touching beside a text field closes the keyboard, which an iPhone has
        // no key for. Buttons, menus and other fields keep their own touch.
        GestureDetector(
          excludeFromSemantics: true,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: child,
        ),
        if (_covered &&
            (_gate.value == Gate.open || _gate.value == Gate.firstAccounts))
          const Positioned.fill(child: ColoredBox(color: Colors.white)),
      ],
    ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
  );
}

class _CannotOpenPage extends ConsumerWidget {
  const _CannotOpenPage({required this.keyLost, required this.onRetry});
  final bool keyLost;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          children: [
            Text(
              keyLost ? t.keyLostTitle : t.openFailedTitle,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            Text(keyLost ? t.keyLostBody : t.openFailedBody),
            const SizedBox(height: 32),
            FilledButton(onPressed: onRetry, child: Text(t.retry)),
            if (keyLost) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => restoreBackup(
                  context,
                  ref,
                  replaces: true,
                  canReadData: false,
                ),
                child: Text(t.restoreFile),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
