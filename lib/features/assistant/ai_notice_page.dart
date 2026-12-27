import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/data/providers.dart';
import '../../l10n/app_localizations.dart';

/// What the AI sends to Google. The only way to turn it on.
class AiNoticePage extends ConsumerStatefulWidget {
  const AiNoticePage({super.key});

  @override
  ConsumerState<AiNoticePage> createState() => _AiNoticePageState();
}

class _AiNoticePageState extends ConsumerState<AiNoticePage> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _answer(bool agreed) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(ownerRepositoryProvider).setAi(agreed);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
                children: [
                  Semantics(
                    header: true,
                    child: Text(t.aiNoticeTitle, style: text.headlineMedium),
                  ),
                  const SizedBox(height: 18),
                  Text(t.aiNoticeIntro),
                  for (final item in [
                    t.aiSendsText,
                    t.aiSendsNames,
                    t.aiSendsTotals,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ExcludeSemantics(child: Text('•')),
                          const SizedBox(width: 10),
                          Expanded(child: Text(item)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(t.aiNoticeFree, style: text.titleSmall),
                  ),
                  const SizedBox(height: 18),
                  Text(t.aiNoticeRest),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_failed) ProblemText(t.saveProblem),
                  FilledButton(
                    onPressed: _busy ? null : () => _answer(true),
                    child: Text(t.aiAgree, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _answer(false),
                    child: Text(t.aiRefuse, textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
