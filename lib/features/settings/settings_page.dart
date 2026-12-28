import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import '../access/setup.dart';
import '../backup/backup_section.dart';
import '../backup/erase.dart';
import 'language.dart';

/// Shown at the bottom, to know which build is on the phone. A test compares it
/// with pubspec.yaml, so that it always follows.
const appVersion = '0.1.0 (16)';

final _googleAccountProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(ownerRepositoryProvider).google(),
);

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final email = ref.watch(_googleAccountProvider).value?.email;
    return SubPage(
      title: t.settings,
      settings: false,
      children: [
        const BackupSection(),
        const SizedBox(height: 24),
        RowLink(t.categories, onTap: () => context.push('/categories')),
        _Row(
          t.lockSetting,
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(180),
            child: Picker(
              semanticLabel: t.lockSetting,
              items: [
                for (final m in lockDelays)
                  (id: '$m', name: m == 0 ? t.lockAtOnce : t.lockAfter(m)),
              ],
              selected: '${ref.watch(lockDelayProvider)}',
              onPick: (m) =>
                  ref.read(lockDelayProvider.notifier).pick(int.parse(m)),
            ),
          ),
        ),
        MergeSemantics(
          child: _Row(
            t.budgetAlerts,
            Switch(
              value: ref.watch(budgetAlertsProvider).value ?? true,
              onChanged: ref.read(budgetRepositoryProvider).setAlerts,
            ),
          ),
        ),
        MergeSemantics(
          child: _Row(
            t.aiSetting,
            Switch(
              value: ref.watch(aiAgreedProvider).value ?? false,
              // On goes through the notice, off is immediate.
              onChanged: (on) => on
                  ? context.push('/ai')
                  : ref.read(ownerRepositoryProvider).setAi(false),
            ),
          ),
        ),
        _Row(
          t.language,
          SizedBox(
            width: 220,
            child: Segments(
              label: t.language,
              items: const [
                (id: 'fr', name: 'Français'),
                (id: 'en', name: 'English'),
              ],
              selected: Localizations.localeOf(context).languageCode,
              onPick: ref.read(languageProvider.notifier).pick,
            ),
          ),
        ),
        _Row(t.googleAccount, Text(email ?? t.googleConnected)),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () =>
              showSheet<void>(context, (_) => _SignOutSheet(email)),
          child: Text(t.signOutKeepData, textAlign: TextAlign.center),
        ),
        const EraseButton(),
        const SizedBox(height: 16),
        Text(
          t.appVersion(appVersion),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// The value goes under the name when both do not fit on a line.
class _Row extends StatelessWidget {
  const _Row(this.name, this.value);
  final String name;
  final Widget value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.line)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runAlignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 4,
      children: [
        Text(name),
        DefaultTextStyle.merge(
          style: const TextStyle(color: AppColors.muted),
          child: value,
        ),
      ],
    ),
  );
}

class _SignOutSheet extends ConsumerStatefulWidget {
  const _SignOutSheet(this.email);
  final String? email;

  @override
  ConsumerState<_SignOutSheet> createState() => _SignOutSheetState();
}

class _SignOutSheetState extends ConsumerState<_SignOutSheet> {
  // The answer can take seconds: the panel does not wait for it to open.
  late final _online = ref.read(googleProvider).online();
  bool _busy = false;
  bool _failed = false;

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      // This panel goes away with the page.
      await ref.read(setupProvider.notifier).signOut();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: SheetBody(
        title: t.signOutTitle,
        actions: [
          FilledButton(
            onPressed: _busy ? null : _signOut,
            child: Text(_busy ? t.signingOut : t.signOut),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(t.staySignedIn),
          ),
        ],
        children: [
          Text(t.signOutBody),
          if (widget.email case final email?) ...[
            const SizedBox(height: 12),
            Text(t.signOutSameAccount(email)),
          ],
          const SizedBox(height: 12),
          FutureBuilder(
            future: _online,
            builder: (_, online) => online.data == false
                ? ProblemText(t.signOutOffline)
                : const SizedBox.shrink(),
          ),
          if (_failed) ProblemText(t.signOutFailed),
        ],
      ),
    );
  }
}
