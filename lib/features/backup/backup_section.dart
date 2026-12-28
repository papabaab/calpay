import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../core/money/format.dart';
import '../../core/money/period.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import 'auto.dart';
import 'backup.dart';
import 'drive.dart';

/// Both come from the app start, which owns the database.
final dataFileProvider = Provider<Future<File> Function()>(
  (_) => throw StateError('No data file'),
);
final putInPlaceProvider = Provider<Future<void> Function(File restored)>(
  (_) => throw StateError('Nothing to restart'),
);

const _reminderAfterDays = 30;

/// Settings: when the last backup was made, a new one, or a restore.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key, this.restore = true});

  /// Whether a restore is offered too.
  final bool restore;

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _close() => setState(() {
    _first.clear();
    _second.clear();
    _open = false;
    _problem = null;
  });

  Future<void> _create() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final today = ref.read(todayProvider);
    final owner = ref.read(ownerRepositoryProvider);
    final lock = ref.read(lockProvider.notifier);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _problem = null;
    });
    Directory? folder;
    var saved = false;
    String? problem;
    try {
      folder = (await ref.read(dataFileProvider)()).parent;
      final copy = await createBackup(
        ref.read(databaseProvider),
        folder,
        password: _first.text,
        today: today,
      );
      // Null when the owner comes back without choosing a place.
      final place = await lock.whilePicking(
        () => FlutterFileDialog.saveFile(
          params: SaveFileDialogParams(
            sourceFilePath: copy.path,
            fileName: 'Calpay ${today.iso}.calpay',
            mimeTypesFilter: const ['application/octet-stream'],
          ),
        ),
      );
      if (place != null) {
        await owner.rememberBackup(today);
        saved = true;
        messenger.showSnackBar(SnackBar(content: Text(t.backupSaved)));
      }
    } catch (_) {
      problem = t.backupFailed;
    } finally {
      if (folder != null) await cleanBackupFiles(folder);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
    if (saved) _close();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final dates = ref.watch(backupDatesProvider).value;
    final ready =
        _first.text.length >= minPasswordLength && _first.text == _second.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(t.backup, style: text.titleMedium)),
        const SizedBox(height: 8),
        if (!_open) ...[
          if (dates != null)
            Text(
              '${lastBackupText(dates.last, ref.watch(todayProvider), t)} '
              '${t.backupWhy}',
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => setState(() => _open = true),
            child: Text(t.createBackup),
          ),
          if (widget.restore) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => restoreBackup(context, ref, replaces: true),
              child: Text(t.restoreFile),
            ),
            if (ref.watch(driveAvailableProvider)) ...[
              const SizedBox(height: 20),
              const _AutoSection(),
            ],
          ],
        ] else ...[
          _PasswordField(
            t.backupPassword(minPasswordLength),
            _first,
            enabled: !_busy,
            onChanged: () => setState(() {}),
          ),
          _PasswordField(
            t.backupPasswordAgain,
            _second,
            enabled: !_busy,
            onChanged: () => setState(() {}),
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              _busy
                  ? t.backupPreparing
                  : _first.text.length < minPasswordLength
                  ? t.passwordCannotBeRecovered
                  : !ready
                  ? t.passwordsDiffer
                  : t.keepPasswordSafe,
            ),
          ),
          const SizedBox(height: 14),
          if (_problem case final p?) ProblemText(p),
          FilledButton(
            onPressed: ready && !_busy ? _create : null,
            child: Text(t.chooseWhereToSave),
          ),
          TextButton(onPressed: _busy ? null : _close, child: Text(t.cancel)),
        ],
      ],
    );
  }
}

/// Backups that go to the owner's Google Drive on their own.
class _AutoSection extends ConsumerStatefulWidget {
  const _AutoSection();

  @override
  ConsumerState<_AutoSection> createState() => _AutoSectionState();
}

class _AutoSectionState extends ConsumerState<_AutoSection> {
  /// The menu shows what was touched, even when nothing came of it: a new one
  /// shows what is true.
  int _tries = 0;

  Future<void> _pick(int every, {required bool on}) async {
    final auto = ref.read(autoBackupProvider.notifier);
    if (every == 0) return auto.turnOff();
    if (on) return auto.setEvery(every);
    await showSheet<void>(context, (_) => _AutoSheet(every));
    if (mounted) setState(() => _tries++);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final auto = ref.watch(autoBackupProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(t.autoBackup)),
        const SizedBox(height: 8),
        Picker(
          key: ValueKey(_tries),
          semanticLabel: t.autoBackup,
          items: [
            for (final days in [0, ...backupEvery])
              (
                id: '$days',
                name: switch (days) {
                  0 => t.autoBackupOff,
                  1 => t.everyDay,
                  7 => t.everyWeek,
                  _ => t.everyMonth,
                },
              ),
          ],
          selected: '${auto?.every ?? 0}',
          onPick: (id) => _pick(int.parse(id), on: auto != null),
        ),
        if (auto != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              auto.sending
                  ? t.autoBackupSending
                  : t.autoBackupLast(formatDay(auto.last, t.localeName)),
            ),
          ),
          if (auto.problem case final p? when !auto.sending) ...[
            const SizedBox(height: 8),
            ProblemText(driveProblemText(p, t)),
            OutlinedButton(
              onPressed: () =>
                  ref.read(autoBackupProvider.notifier).run(retry: true),
              child: Text(t.retry),
            ),
          ],
        ],
      ],
    );
  }
}

String driveProblemText(DriveProblem problem, AppLocalizations t) =>
    switch (problem) {
      DriveProblem.offline => t.driveOffline,
      DriveProblem.notAllowed => t.driveNotAllowed,
      DriveProblem.full => t.driveFull,
      DriveProblem.failed => t.driveFailed,
    };

/// Asks for the password, then for Google's agreement, and sends a first
/// backup.
class _AutoSheet extends ConsumerStatefulWidget {
  const _AutoSheet(this.every);
  final int every;

  @override
  ConsumerState<_AutoSheet> createState() => _AutoSheetState();
}

class _AutoSheetState extends ConsumerState<_AutoSheet> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _turnOn() async {
    final t = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref
          .read(autoBackupProvider.notifier)
          .turnOn(widget.every, _first.text);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = driveProblemText(
          e is DriveProblem ? e : DriveProblem.failed,
          t,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final long = _first.text.length >= minPasswordLength;
    final ready = long && _first.text == _second.text;
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: t.autoBackup,
        actions: [
          FilledButton(
            onPressed: ready && !_busy ? _turnOn : null,
            child: Text(_busy ? t.autoBackupSending : t.autoBackupTurnOn),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(t.cancel),
          ),
        ],
        children: [
          Text(t.autoBackupHow(backupsKept)),
          const SizedBox(height: 14),
          _PasswordField(
            t.backupPassword(minPasswordLength),
            _first,
            enabled: !_busy,
            onChanged: () => setState(() {}),
          ),
          _PasswordField(
            t.backupPasswordAgain,
            _second,
            enabled: !_busy,
            onChanged: () => setState(() {}),
          ),
          Text(long && !ready ? t.passwordsDiffer : t.autoBackupPassword),
          const SizedBox(height: 14),
          if (_problem case final p?) ProblemText(p),
        ],
      ),
    );
  }
}

String lastBackupText(Day? last, Day today, AppLocalizations t) {
  if (last == null) return t.backupNever;
  final days = today.utc.difference(last.utc).inDays;
  if (days <= 0) return t.backupToday;
  return days == 1 ? t.backupYesterday : t.backupDaysAgo(days);
}

/// Shown on the first page once the last backup, or the first account when
/// there is none, is over 30 days old.
class BackupReminder extends ConsumerWidget {
  const BackupReminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final dates = ref.watch(backupDatesProvider).value;
    final from = dates?.last ?? dates?.since;
    final auto = ref.watch(autoBackupProvider).value;
    final late = auto != null && auto.isLate(today);
    if (!late &&
        (from == null || !today.isAfter(from.plusDays(_reminderAfterDays)))) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            late
                ? t.autoBackupLate(formatDay(auto.last, t.localeName))
                : '${lastBackupText(dates!.last, today, t)} ${t.backupWhy}',
          ),
          TextButton(
            onPressed: () => context.push('/settings'),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(
              late ? t.settings : t.createBackup,
              style: const TextStyle(decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks a file, asks for its password, then restarts the app on its content.
/// [replaces]: there is something on this phone to lose.
Future<void> restoreBackup(
  BuildContext context,
  WidgetRef ref, {
  required bool replaces,
  bool canReadData = true,
}) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final lock = ref.read(lockProvider.notifier);
  final putInPlace = ref.read(putInPlaceProvider);
  final owner = canReadData ? ref.read(ownerRepositoryProvider) : null;
  final data = await ref.read(dataFileProvider)();
  final google = await owner?.google();
  File? picked;
  try {
    // No file type filter: some apps give a backup another type.
    final path = await lock.whilePicking(
      () => FlutterFileDialog.pickFile(
        params: const OpenFileDialogParams(copyFileToCacheDir: true),
      ),
    );
    if (path == null) return;
    picked = File(path);
    await _backInFront();
    if (!context.mounted) return;
    final restored = await showSheet<File>(
      context,
      (_) => _RestoreSheet(
        explanation: [
          if (replaces) t.restoreReplaces,
          t.restoreReopens,
        ].join(' '),
        prepare: (password) => prepareRestore(
          picked!,
          data.parent,
          password: password,
          google: google,
        ),
      ),
    );
    if (restored != null) await putInPlace(restored);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(t.restoreFailed)));
  } finally {
    if (picked != null) {
      // Its only copy on iPhone, whatever its name.
      if (Platform.isIOS && picked.existsSync()) picked.deleteSync();
      await cleanPickedFiles(picked.parent.parent);
    }
    await cleanBackupFiles(data.parent);
  }
}

/// The phone gives the file before the app is visible again. A keyboard asked for
/// at that moment never shows.
Future<void> _backInFront() async {
  final state = WidgetsBinding.instance.lifecycleState;
  if (state == null || state == AppLifecycleState.resumed) return;
  final back = Completer<void>();
  final listener = AppLifecycleListener(onResume: back.complete);
  await back.future;
  listener.dispose();
}

class _RestoreSheet extends StatefulWidget {
  const _RestoreSheet({required this.explanation, required this.prepare});
  final String explanation;
  final Future<File> Function(String password) prepare;

  @override
  State<_RestoreSheet> createState() => _RestoreSheetState();
}

class _RestoreSheetState extends State<_RestoreSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final file = await widget.prepare(_password.text);
      if (mounted) Navigator.pop(context, file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = switch (e) {
          RestoreProblem.wrongPassword => t.restoreWrongPassword,
          RestoreProblem.damaged => t.restoreDamaged,
          RestoreProblem.newerVersion => t.restoreNewer,
          _ => t.restoreFailed,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Closing it halfway would leave the restore running unseen.
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: t.restoreTitle,
        actions: [
          FilledButton(
            onPressed: _busy || _password.text.isEmpty ? null : _restore,
            child: Text(_busy ? t.restoring : t.restore),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(t.cancel),
          ),
        ],
        children: [
          Text(widget.explanation),
          const SizedBox(height: 14),
          _PasswordField(
            t.filePassword,
            _password,
            enabled: !_busy,
            autofocus: true,
            onChanged: () => setState(() => _problem = null),
          ),
          if (_problem case final p?) ProblemText(p),
        ],
      ),
    );
  }
}

/// Hidden until the owner touches the eye. Not a [Labeled]: it makes one item
/// of all it contains, so a screen reader could not reach the eye.
class _PasswordField extends StatefulWidget {
  const _PasswordField(
    this.label,
    this.controller, {
    required this.onChanged,
    required this.enabled,
    this.autofocus = false,
  });
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool enabled;
  final bool autofocus;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              widget.label,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 5),
          Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              enabled: widget.enabled,
              autofocus: widget.autofocus,
              obscureText: _hidden,
              enableSuggestions: false,
              autocorrect: false,
              onChanged: (_) => widget.onChanged(),
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  tooltip: _hidden ? t.showPassword : t.hidePassword,
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
