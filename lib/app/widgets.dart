import 'dart:math' show min;

import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/data/entry_repository.dart' show NamedItem;
import '../core/money/format.dart';
import '../core/money/period.dart';
import '../l10n/app_localizations.dart';
import 'theme.dart';

/// Round grey button of the mockup: back, settings, previous, next.
class RoundButton extends StatelessWidget {
  const RoundButton(this.icon, {super.key, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton.filled(
    onPressed: onTap,
    tooltip: label,
    icon: Icon(icon),
    style: IconButton.styleFrom(
      backgroundColor: AppColors.soft,
      foregroundColor: AppColors.ink,
      fixedSize: const Size.square(48),
    ),
  );
}

/// Opens the settings, or goes back to them when this page came from there.
void openSettings(BuildContext context) {
  const path = '/settings';
  final open = GoRouter.of(context).routerDelegate.currentConfiguration.matches;
  if (open.any((m) => m.matchedLocation == path)) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.settings.name == path);
  } else {
    context.push(path);
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader(
    this.title, {
    super.key,
    this.back = false,
    this.settings = true,
  });
  final String title;
  final bool back;

  /// False where the settings cannot be reached, and on their own page.
  final bool settings;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (back) ...[
        RoundButton(
          Icons.chevron_left_rounded,
          label: AppLocalizations.of(context).back,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium,
            // Already large, and it takes its room from the page.
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
      ),
      // Same height with or without a button.
      if (settings) ...[
        const SizedBox(width: 12),
        RoundButton(
          Icons.tune_rounded,
          label: AppLocalizations.of(context).settings,
          onTap: () => openSettings(context),
        ),
      ] else
        const SizedBox(height: 48),
    ],
  );
}

/// A header and a main button that stay on screen, around content that scrolls.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.header,
    required this.child,
    this.bottom,
  });

  /// Around the content of a page. The header brings the rest of the top.
  static const padding = EdgeInsets.fromLTRB(20, 4, 20, 16);

  final Widget header;
  final Widget child;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left out while typing on a phone held sideways: the field needs the
        // room. The rest keeps its place, so the keyboard stays open.
        if (box.maxHeight < 240)
          const SizedBox.shrink()
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: header,
          ),
        Expanded(child: child),
        if (bottom != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: bottom,
          ),
      ],
    ),
  );
}

/// A page above the tabs: back button, scrolling content, and a main button
/// that stays on screen.
class SubPage extends StatefulWidget {
  const SubPage({
    super.key,
    required this.title,
    required List<Widget> this.children,
    this.settings = true,
    this.bottom,
  }) : body = null;

  /// For content that scrolls by itself, or does not scroll.
  const SubPage.body({
    super.key,
    required this.title,
    required Widget this.body,
    this.bottom,
  }) : children = null,
       settings = true;

  final String title;
  final List<Widget>? children;
  final Widget? body;
  final bool settings;
  final Widget? bottom;

  @override
  State<SubPage> createState() => _SubPageState();
}

class _SubPageState extends State<SubPage> {
  @override
  void initState() {
    super.initState();
    // A message from the page before would cover the main button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).removeCurrentSnackBar();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PageFrame(
        header: PageHeader(widget.title, back: true, settings: widget.settings),
        bottom: widget.bottom,
        child:
            widget.body ??
            SingleChildScrollView(
              padding: PageFrame.padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children!,
              ),
            ),
      ),
    ),
  );
}

/// Every question to the owner comes in a panel from the bottom of the screen,
/// never in a centred alert.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: builder,
    );

class SheetBody extends StatelessWidget {
  const SheetBody({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
  });
  final String title;
  final List<Widget> children;

  /// Full-width buttons, main one first.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    // Stays above the keyboard.
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontSize: 20),
            ),
          ),
          const SizedBox(height: 14),
          ...children,
          for (final (i, a) in actions.indexed) ...[
            SizedBox(height: i == 0 ? 18 : 8),
            a,
          ],
        ],
      ),
    ),
  );
}

/// One choice out of a few, side by side. Scrolls when there are many.
class Segments extends StatelessWidget {
  const Segments({
    super.key,
    required this.label,
    required this.items,
    required this.selected,
    required this.onPick,
  });
  final String label;
  final List<NamedItem> items;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final choices = [
      for (final i in items)
        Choice(
          label: i.name,
          selected: i.id == selected,
          onTap: () => onPick(i.id),
          radius: 11,
          color: i.id == selected ? Colors.white : AppColors.soft,
        ),
    ];
    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.soft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: items.length > 4
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: choices),
              )
            : Row(children: [for (final c in choices) Expanded(child: c)]),
      ),
    );
  }
}

class Choice extends StatelessWidget {
  const Choice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.radius,
    required this.color,
    this.border,
  });

  /// A chip, yellow when selected.
  const Choice.chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  }) : radius = 24,
       color = selected ? AppColors.yellow : Colors.white,
       border = selected ? AppColors.ink : AppColors.line;

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double radius;
  final Color color;
  final Color? border;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: border == null
              ? BorderSide.none
              : BorderSide(color: border!, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              widthFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A figure is shrunk rather than cut or wrapped.
class OneLine extends StatelessWidget {
  const OneLine(this.text, this.style, {super.key});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, style: style),
  );
}

/// Whether the balances and the cashflow are readable. Hidden at each unlock:
/// it goes away with the tabs, and is kept nowhere.
class AmountsShown extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

final amountsShownProvider = NotifierProvider.autoDispose<AmountsShown, bool>(
  AmountsShown.new,
);

/// Stands for any amount: its length says nothing.
const hiddenAmount = '\u2022\u2022\u2022\u2022\u2022';

/// An amount that the eye hides.
class HideableAmount extends ConsumerWidget {
  const HideableAmount(this.text, this.style, {super.key});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(amountsShownProvider)
      ? OneLine(text, style)
      : Semantics(
          label: AppLocalizations.of(context).amountHidden,
          excludeSemantics: true,
          child: OneLine(hiddenAmount, style),
        );
}

/// Shows or hides every amount of the tabs Cashflow and Accounts.
class AmountsEye extends ConsumerWidget {
  const AmountsEye({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final shown = ref.watch(amountsShownProvider);
    return RoundButton(
      shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      label: shown ? t.hideAmounts : t.showAmounts,
      onTap: ref.read(amountsShownProvider.notifier).toggle,
    );
  }
}

/// The label stays above its field, never inside it.
class Labeled extends StatelessWidget {
  const Labeled(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 5),
          child,
        ],
      ),
    ),
  );
}

/// How far [value] is on the way to [of].
class ProgressBar extends StatelessWidget {
  const ProgressBar(
    this.value, {
    super.key,
    required this.of,
    this.highlight = false,
  });
  final int value;
  final int of;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    height: 10,
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: AppColors.line,
      borderRadius: BorderRadius.circular(5),
    ),
    child: FractionallySizedBox(
      widthFactor: value >= of ? 1 : value / of,
      child: Container(
        decoration: BoxDecoration(
          color: highlight ? AppColors.yellow : AppColors.ink,
          border: highlight
              ? Border.all(color: AppColors.ink, width: 1.5)
              : null,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    ),
  );
}

/// Two fields side by side, or one above the other when text is large.
class Pair extends StatelessWidget {
  const Pair(this.left, this.right, {super.key});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) > 22
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8, // some have no space of their own
          children: [left, right],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        );
}

class AmountField extends StatelessWidget {
  const AmountField(
    this.controller, {
    super.key,
    this.decimals = false,
    this.signed = false,
    this.onChanged,
    this.error,
    this.style,
    this.semanticLabel,
    this.autofocus = false,
  });
  final TextEditingController controller;
  final bool decimals;
  final bool signed;
  final VoidCallback? onChanged;
  final String? error;
  final TextStyle? style;
  final String? semanticLabel;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.numberWithOptions(
        decimal: decimals,
        signed: signed,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(
            '[0-9 \u00a0\u202f${decimals ? '.,' : ''}${signed ? '\u2212\\-' : ''}]',
          ),
        ),
        LengthLimitingTextInputFormatter(20),
      ],
      style: style,
      decoration: InputDecoration(
        errorText: error,
        // Large figures, same height as the other fields.
        contentPadding: style == null
            ? null
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      ),
      onChanged: (_) => onChanged?.call(),
    ),
  );
}

class Picker extends StatefulWidget {
  const Picker({
    super.key,
    required this.items,
    required this.selected,
    required this.onPick,
    this.semanticLabel,
  });
  final List<NamedItem> items;
  final String? selected;
  final ValueChanged<String> onPick;
  final String? semanticLabel;

  @override
  State<Picker> createState() => _PickerState();
}

class _PickerState extends State<Picker> {
  final _menu = OverlayPortalController();
  bool _open = false;

  void _opened(bool open) {
    // Leaves the menu the room of the keyboard.
    if (open) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open = open);
  }

  void _close() {
    _menu.hide();
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final screen = MediaQuery.of(context);
    final radius = BorderRadius.circular(14);
    final menu = CustomDropdown<NamedItem>(
      items: widget.items,
      initialItem: widget.items
          .where((i) => i.id == widget.selected)
          .firstOrNull,
      // Also called when the page itself changes the value.
      onChanged: (i) {
        if (i != null && i.id != widget.selected) widget.onPick(i.id);
      },
      hintText: '',
      hintBuilder: (_, _, _) => _closed('', style),
      headerBuilder: (_, i, _) => _closed(i.name, style),
      listItemBuilder: (_, i, selected, _) => Semantics(
        button: true,
        selected: selected,
        child: Text(i.name, style: style),
      ),
      overlayController: _menu,
      visibility: _opened,
      // Half the screen always fits above or below the field.
      overlayHeight: min(
        320,
        (screen.size.height - screen.viewPadding.vertical) / 2,
      ),
      closedHeaderPadding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
      expandedHeaderPadding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
      listItemPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: CustomDropdownDecoration(
        closedFillColor: Colors.white,
        expandedFillColor: Colors.white,
        closedBorder: Border.all(color: AppColors.line, width: 1.5),
        expandedBorder: Border.all(color: AppColors.ink, width: 2),
        closedBorderRadius: radius,
        expandedBorderRadius: radius,
        listItemDecoration: const ListItemDecoration(
          selectedColor: AppColors.soft,
          highlightColor: AppColors.soft,
          splashColor: AppColors.soft,
        ),
      ),
      // The area with which the package closes the menu has no name: a screen
      // reader would stop on it. No BlockSemantics here: it also hides the field,
      // to which Android ties the menu, and the choices are no longer read.
      canCloseOutsideBounds: false,
      animation: CustomDropdownAnimation(
        builder: (_, animation, _, child) => TapRegion(
          consumeOutsideTaps: true,
          onTapOutside: (_) => _close(),
          child: FadeTransition(opacity: animation, child: child),
        ),
      ),
    );
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _open) _close();
      },
      child: menu,
    );
  }

  Widget _closed(String value, TextStyle? style) => Semantics(
    button: true,
    label: widget.semanticLabel,
    child: Text(
      value,
      style: style,
      maxLines: 2, // large text
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// A calendar in a panel. Null: closed without an answer.
Future<Day?> pickDay(
  BuildContext context, {
  required Day shown,
  required Day last,
  Day? first,
}) async {
  DateTime local(Day d) => DateTime(d.year, d.month, d.day);
  final picked = await showSheet<DateTime>(
    context,
    (context) => SheetBody(
      title: AppLocalizations.of(context).pickDay,
      children: [
        CalendarDatePicker(
          initialDate: local(shown),
          firstDate: local(first ?? Day(2000, 1, 1)),
          lastDate: local(last),
          onDateChanged: (d) => Navigator.pop(context, d),
        ),
      ],
    ),
  );
  return picked == null ? null : Day.of(picked);
}

/// Opens the calendar. Unless [last] is given, days after [today] cannot be
/// picked.
class DayField extends StatelessWidget {
  const DayField({
    super.key,
    required this.day,
    required this.today,
    required this.onPick,
    this.first,
    this.last,
  });

  /// Null: not known yet.
  final Day? day;
  final Day today;
  final ValueChanged<Day> onPick;
  final Day? first;
  final Day? last;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final picked = await pickDay(
            context,
            shown: day ?? today,
            first: first,
            last: last ?? today,
          );
          if (picked != null) onPick(picked);
        },
        child: InputDecorator(
          decoration: const InputDecoration(),
          child: Text(switch (day) {
            null => t.pickDay,
            final d when d == today =>
              t.today[0].toUpperCase() + t.today.substring(1),
            final d => formatShortDay(d, t.localeName),
          }),
        ),
      ),
    );
  }
}

/// A line of a list that opens something.
class RowLink extends StatelessWidget {
  const RowLink(
    this.title, {
    super.key,
    required this.onTap,
    this.subtitle,
    this.muted = false,
  });
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: muted ? AppColors.muted : AppColors.ink,
                  ),
                ),
                if (subtitle case final s?)
                  Text(s, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    ),
  );
}

/// Explains why nothing was saved, next to the button that was pressed.
class ProblemText extends StatelessWidget {
  const ProblemText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: AppColors.danger),
      ),
    ),
  );
}

/// The figures could not be read.
class LoadFailed extends StatelessWidget {
  const LoadFailed({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.loadFailed),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: Text(t.retry)),
      ],
    );
  }
}
