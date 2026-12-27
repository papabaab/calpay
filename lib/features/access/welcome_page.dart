import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets.dart';
import '../../core/data/owner_repository.dart' show SetupStep;
import '../../l10n/app_localizations.dart';
import '../backup/backup_section.dart';
import '../backup/erase.dart';
import 'google.dart';
import 'lock.dart';
import 'setup.dart';

/// First launch, or after a sign-out: the only step that needs internet.
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key});

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  bool _busy = false;
  SignInProblem? _problem;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    SignInProblem? problem;
    try {
      await ref.read(setupProvider.notifier).signIn();
    } on SignInProblem catch (e) {
      problem = e;
    } catch (_) {
      problem = SignInProblem.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final otherAccount = _problem == SignInProblem.otherAccount;
    // Copying or erasing the data takes more than a Google account: the phone
    // must recognise the owner first.
    if (otherAccount && !ref.watch(lockProvider)) return const _ChangeAccount();
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/images/welcome.png',
                    height: min(400, MediaQuery.heightOf(context) * 0.45),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                  SafeArea(
                    top: false,
                    bottom: false,
                    minimum: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 14,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Calpay',
                            style: text.headlineLarge?.copyWith(fontSize: 40),
                          ),
                        ),
                        Text(
                          ref.watch(setupProvider) == SetupStep.signedOut
                              ? t.signedOutBody
                              : t.welcomeBody,
                          style: text.bodyLarge?.copyWith(fontSize: 18),
                        ),
                        Text(t.welcomePrivacy, style: text.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_problem case final p?)
                  ProblemText(switch (p) {
                    SignInProblem.offline => t.signInOffline,
                    SignInProblem.stopped => t.signInStopped,
                    SignInProblem.failed => t.signInFailed,
                    SignInProblem.otherAccount => t.otherAccount,
                  }),
                FilledButton(
                  onPressed: _busy ? null : _signIn,
                  child: Text(
                    _busy
                        ? t.signingIn
                        : _problem == null
                        ? t.continueWithGoogle
                        : otherAccount
                        ? t.pickOtherAccount
                        : t.retry,
                    textAlign: TextAlign.center,
                  ),
                ),
                if (otherAccount) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : () => unlockApp(context, ref),
                    child: Text(t.backUpThenErase, textAlign: TextAlign.center),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown over the sign-in while the app is unlocked. Going back locks it.
class _ChangeAccount extends ConsumerWidget {
  const _ChangeAccount();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => ref.read(lockProvider.notifier).lock(),
      child: SubPage(
        title: t.changeAccount,
        settings: false, // out of reach until signed in
        children: [
          Text(t.changeAccountBody),
          const SizedBox(height: 24),
          const BackupSection(restore: false),
          const SizedBox(height: 16),
          const EraseButton(),
        ],
      ),
    );
  }
}
