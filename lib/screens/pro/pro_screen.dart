import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/premium/premium_cubit.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/ports.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_fit.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';
import '../../widgets/purchase_gate.dart';
import '../settings/delete_account_sheet.dart' show subscriptionStoreName;
import '../settings/settings_screen.dart' show legalUrl;

/// Screw Out Pro: what it opens, the two plans (yearly picked first) and the
/// billing terms in full next to the button. Only ever opened by the player.
class ProScreen extends StatefulWidget {
  const ProScreen({super.key, required this.source});

  /// What the player tapped to get here (analytics only).
  final String source;

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  String _plan = Products.proYearly;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    RetentionEvents.of(context.read<AnalyticsPort>()).proViewed(source: widget.source);
  }

  Future<void> _buy() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await buyWithFeedback(context, _plan);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final store = context.read<PurchasesPort>();
    final isPro = context.watch<PremiumCubit>().state.isPro;
    final trial = store.trialDaysOf(_plan);
    final price = store.priceOf(_plan);
    final small = BpType.monoBody.copyWith(fontSize: 11, color: BpColor.textSecondary);

    return BpScreenScaffold(
      caption: l.proTitle,
      title: l.proHeadline,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(BpSpace.screen, 20, BpSpace.screen, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BpOutlined(
              fill: BpColor.card,
              child: Column(
                children: [
                  for (final (i, (icon, text)) in [
                    (Symbols.calendar_month_sharp, l.proPerkArchive),
                    (Symbols.local_fire_department_sharp, l.proPerkSaver),
                    (Symbols.layers_sharp, l.proPerkThemes),
                    (Symbols.block_sharp, l.proPerkAds),
                    (Symbols.lightbulb_sharp, l.proPerkHelp),
                    (Symbols.toll_sharp, l.proPerkCoins(Products.proMonthlyCoins)),
                  ].indexed)
                    Container(
                      decoration: i == 0
                          ? null
                          : const BoxDecoration(border: Border(top: BorderSide(color: BpColor.divider, width: BpSize.hairline))),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Icon(icon, size: 20, color: i < 2 ? BpColor.action : BpColor.line),
                          const SizedBox(width: 12),
                          Expanded(child: Text(text, style: BpType.body.copyWith(fontSize: 14, height: 1.25, color: BpColor.line))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottom: Padding(
        padding: EdgeInsets.fromLTRB(BpSpace.screen, 12, BpSpace.screen, bpBottom(context, 16)),
        child: isPro
            ? BpOutlined(
                color: BpColor.action,
                padding: const EdgeInsets.all(16),
                child: Text(l.proActive, textAlign: TextAlign.center, style: BpType.label.copyWith(color: BpColor.action)),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _PlanTile(
                            name: l.proYearly,
                            price: store.priceOf(Products.proYearly),
                            note: switch (store.perMonthOf(Products.proYearly)) {
                              final p? => l.proPerMonth(p),
                              null => null,
                            },
                            tag: l.proBestValue,
                            selected: _plan == Products.proYearly,
                            onTap: () => setState(() => _plan = Products.proYearly),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PlanTile(
                            name: l.proMonthly,
                            price: store.priceOf(Products.proMonthly),
                            selected: _plan == Products.proMonthly,
                            onTap: () => setState(() => _plan = Products.proMonthly),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  BpPrimaryButton(
                    height: 58,
                    shadow: BpSize.hardShadowLarge,
                    onPressed: _busy || price == null ? null : _buy,
                    child: Text(
                      trial == null ? l.proGet : l.proStartTrial(trial),
                      style: BpType.monoButtonBold.copyWith(fontSize: 14, color: BpColor.ink),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    [
                      if (trial != null && price != null) '${l.proTrialDays(trial)} · ${l.proThenPrice(price)}.',
                      trial != null ? l.proTrialTerms : l.proCancelAnytime(subscriptionStoreName(l)),
                    ].join(' '),
                    style: small.copyWith(fontSize: 10),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _TextLink(l.restore, () => restoreWithFeedback(context)),
                      _TextLink(l.termsOfUse, () => launchUrl(Uri.parse(legalUrl('terms')), mode: LaunchMode.externalApplication)),
                      _TextLink(l.privacyPolicy, () => launchUrl(Uri.parse(legalUrl('privacy')), mode: LaunchMode.externalApplication)),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BpType.caption.copyWith(
                letterSpacing: .2,
                color: BpColor.textSecondary,
                decoration: TextDecoration.underline,
                decorationColor: BpColor.lineMuted,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One plan: name, price, and (yearly) what that is per month.
class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.name, required this.price, required this.selected, required this.onTap, this.note, this.tag});

  final String name;
  final String? price;
  final String? note;
  final String? tag;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        bpUiTick?.call();
        onTap();
      },
      child: BpOutlined(
        color: selected ? BpColor.action : BpColor.lineMuted,
        width: selected ? BpSize.emphasis : BpSize.stroke,
        fill: BpColor.card,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: BpType.label.copyWith(color: BpColor.line)),
                ),
                const SizedBox(width: 6),
                BpDiamond(size: 14, filled: selected, color: selected ? BpColor.action : BpColor.lineMuted),
              ],
            ),
            const SizedBox(height: 6),
            BpShrinkToFit(child: Text(price ?? '-', style: BpType.title.copyWith(color: BpColor.line))),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(note!, style: BpType.caption.copyWith(letterSpacing: .4, color: BpColor.textMuted)),
            ],
            if (tag != null) ...[
              const SizedBox(height: 4),
              Text(tag!, style: BpType.caption.copyWith(letterSpacing: .8, color: BpColor.action)),
            ],
          ],
        ),
      ),
    ),
  );
}
