import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import '../access/setup.dart';
import 'backup_section.dart';

/// Removes the data and its key, then restarts the app. Comes from the app
/// start, which owns the database.
final eraseProvider = Provider<Future<void> Function()>(
  (_) => throw StateError('Nothing to erase'),
);

class EraseButton extends StatelessWidget {
  const EraseButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => showSheet<void>(context, (_) => const _EraseSheet()),
    child: Text(AppLocalizations.of(context).eraseAll),
  );
}

class _EraseSheet extends ConsumerStatefulWidget {
  const _EraseSheet();

  @override
  ConsumerState<_EraseSheet> createState() => _EraseSheetState();
}

class _EraseSheetState extends ConsumerState<_EraseSheet> {
  bool _busy = false;

  Future<void> _erase() async {
    final erase = ref.read(eraseProvider);
    setState(() => _busy = true);
    await ref.read(setupProvider.notifier).leaveGoogle();
    await erase(); // this panel goes away with the whole app
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final dates = ref.watch(backupDatesProvider).value;
    // Over the sign-in page, nothing else closes this panel on lock.
    ref.listen(lockProvider, (_, locked) {
      if (locked && !_busy && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.pop(context);
      }
    });
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: t.eraseTitle,
        actions: [
          FilledButton(
            onPressed: _busy ? null : _erase,
            child: Text(_busy ? t.erasing : t.erase),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(t.keepData),
          ),
        ],
        children: [
          Text(t.eraseBody),
          if (dates != null) ...[
            const SizedBox(height: 12),
            Text(lastBackupText(dates.last, ref.watch(todayProvider), t)),
          ],
        ],
      ),
    );
  }
}
