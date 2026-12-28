import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'setup.dart';

/// First launch. No account and no internet are needed.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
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
                          t.welcomeBody,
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
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: ref.read(setupProvider.notifier).begin,
                child: Text(t.begin, textAlign: TextAlign.center),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
