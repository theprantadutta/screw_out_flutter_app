import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/blueprint_tokens.dart';
import '../l10n/app_localizations.dart';
import '../l10n/content_l10n.dart';
import '../presentation/bloc/premium/premium_cubit.dart';
import '../presentation/bloc/progress/progress_cubit.dart';
import '../router/routes.dart';
import '../services/analytics/retention_events.dart';
import '../services/cosmetics.dart';
import '../services/ports.dart';
import '../services/progress_service.dart';
import 'bp/bp_buttons.dart';
import 'bp/bp_grid.dart';
import 'purchase_gate.dart';

/// The one-time starter pack: coins plus the Warm Copper theme.
abstract final class StarterPack {
  /// Sheets cleared before it is offered.
  static const fromSheets = 10;

  static const theme = 'copper';
  static const _seenKey = 'starter_pack_seen';

  /// Null when it must not be offered: too early, Pro, the store has no
  /// price for it, or the player already has its theme (which is also true
  /// once the pack is bought).
  static String? offer(ProgressSnapshot progress, PurchasesPort store, {required bool isPro}) {
    if (isPro || progress.clears.length < fromSheets || progress.unlocked.contains(theme)) return null;
    return store.priceOf(Products.starterPack);
  }

  /// True when it cannot be read: no mark rather than one that never goes.
  static Future<bool> seen() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_seenKey) ?? false;
    } on Object {
      return true;
    }
  }

  static Future<void> markSeen() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_seenKey, true);
    } on Object {
      // Only the small mark on Home depends on it.
    }
  }
}

/// The offer on the Themes screen.
class StarterPackCard extends StatefulWidget {
  const StarterPackCard({super.key, required this.price});

  final String price;

  @override
  State<StarterPackCard> createState() => _StarterPackCardState();
}

class _StarterPackCardState extends State<StarterPackCard> {
  @override
  void initState() {
    super.initState();
    RetentionEvents.of(context.read<AnalyticsPort>()).starterPackShown();
    unawaited(StarterPack.markSeen());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Cosmetics.resolve(StarterPack.theme);
    return BpOutlined(
      color: BpColor.action,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.starterTitle, style: BpType.button.copyWith(fontSize: 15, color: BpColor.action)),
          const SizedBox(height: 4),
          Text(
            l.starterBody(Products.starterPackCoins, l.themeName(theme)),
            style: BpType.caption.copyWith(color: BpColor.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 10),
          BpPrimaryButton(
            height: 46,
            onPressed: () => buyWithFeedback(context, Products.starterPack),
            child: Text(l.themesBundleBuy(widget.price), style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
          ),
        ],
      ),
    );
  }
}

/// Home's Themes button, with a small yellow square until the offer has been
/// seen once.
class ThemesButton extends StatefulWidget {
  const ThemesButton({super.key});

  @override
  State<ThemesButton> createState() => _ThemesButtonState();
}

class _ThemesButtonState extends State<ThemesButton> {
  bool _seen = true;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final seen = await StarterPack.seen();
    if (mounted && seen != _seen) setState(() => _seen = seen);
  }

  Future<void> _open() async {
    await context.push(AppRoutes.themes);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<ProgressCubit>().state;
    final isPro = context.watch<PremiumCubit>().state.isPro;
    final store = context.read<PurchasesPort>();
    return BpOutlineButton(
      onPressed: _open,
      child: ListenableBuilder(
        listenable: store.pricesChanged,
        builder: (context, _) {
          final mark = !_seen && StarterPack.offer(progress, store, isPro: isPro) != null;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(AppLocalizations.of(context).themes, style: BpType.monoSmallButton)),
              if (mark) ...[
                const SizedBox(width: 7),
                const ColoredBox(color: BpColor.action, child: SizedBox.square(dimension: 8)),
              ],
            ],
          );
        },
      ),
    );
  }
}
