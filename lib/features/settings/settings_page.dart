import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../access/lock.dart';
import '../backup/auto.dart';
import '../backup/backup_section.dart';
import '../backup/erase.dart';
import 'language.dart';

/// Shown at the bottom, to know which build is on the phone. A test compares it
/// with pubspec.yaml, so that it always follows.
const appVersion = '0.1.0 (18)';

final _googleAccountProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(ownerRepositoryProvider).watchGoogle(),
);

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final google = ref.watch(_googleAccountProvider).value;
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
        if (ref.watch(aiAvailableProvider))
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
        if (google != null)
          _Row(t.googleAccount, Text(google.email ?? t.googleConnected)),
        const SizedBox(height: 16),
        if (google != null)
          TextButton(
            onPressed: () => _unlinkGoogle(context, ref),
            child: Text(t.unlinkGoogle, textAlign: TextAlign.center),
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

Future<void> _unlinkGoogle(BuildContext context, WidgetRef ref) async {
  final t = AppLocalizations.of(context);
  final auto = ref.read(autoBackupProvider.notifier);
  final sure = await showSheet<bool>(
    context,
    (context) => SheetBody(
      title: t.unlinkGoogleTitle,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.unlinkGoogle),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
      children: [Text(t.unlinkGoogleBody)],
    ),
  );
  if (sure ?? false) await auto.forgetGoogle();
}
