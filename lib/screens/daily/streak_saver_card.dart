import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/premium/premium_cubit.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/ports.dart';
import '../../services/progress_service.dart';
import '../../services/streak_saver.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';

/// "Keep your 12-day streak?" on the daily screen, the day after a miss.
class StreakSaverCard extends StatefulWidget {
  const StreakSaverCard({super.key, required this.streak, required this.today});

  final int streak;
  final DateTime today;

  @override
  State<StreakSaverCard> createState() => _StreakSaverCardState();
}

class _StreakSaverCardState extends State<StreakSaverCard> {
  bool _busy = false;

  bool get _free =>
      context.read<PremiumCubit>().state.isPro &&
      StreakSaver.freeWithPro(context.read<ProgressCubit>().state, widget.today);

  RetentionEvents get _events => RetentionEvents.of(context.read<AnalyticsPort>());

  @override
  void initState() {
    super.initState();
    _events.streakSaver(stage: 'offered', streak: widget.streak, via: _free ? 'pro' : 'coins');
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l = AppLocalizations.of(context);
    final free = _free;
    final events = _events;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final sound = context.read<SoundPort>();
    final ok = await context.read<ProgressService>().saveStreak(
      widget.today,
      isPro: context.read<PremiumCubit>().state.isPro,
    );
    if (ok) {
      events.streakSaver(stage: 'used', streak: widget.streak, via: free ? 'pro' : 'coins');
      sound.play(Sfx.rescue);
    }
    // Saving removes this card, so the toast goes on the overlay directly.
    if (overlay != null && overlay.mounted) {
      showBpToastOn(overlay, ok ? l.streakSavedToast : l.notEnoughCoins, kind: ok ? BpToastKind.success : BpToastKind.error);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    context.watch<PremiumCubit>();
    context.watch<ProgressCubit>();
    return BpOutlined(
      color: BpColor.action,
      fill: BpColor.card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.local_fire_department_sharp, size: 22, color: BpColor.action),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l.streakSaverTitle(widget.streak), style: BpType.cardTitle.copyWith(height: 1.2, color: BpColor.line)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l.streakSaverBody, style: BpType.monoBody.copyWith(fontSize: 11, color: BpColor.textSecondary)),
          const SizedBox(height: 12),
          BpOutlineButton(
            color: BpColor.action,
            textColor: BpColor.action,
            onPressed: _busy ? null : _save,
            child: Text(_free ? l.streakSaverFree : l.streakSaverBuy(StreakSaver.price)),
          ),
        ],
      ),
    );
  }
}
