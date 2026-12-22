import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/generator/daily.dart';
import '../../game/generator/weekend.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/content_l10n.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../presentation/bloc/settings/settings_cubit.dart';
import '../../router/routes.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/cosmetics.dart';
import '../../services/level_repository.dart';
import '../../services/ports.dart';
import '../../services/progress_service.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_directional.dart';
import '../../widgets/bp/bp_framed_sheet.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';
import '../chapter_complete/chapter_complete_screen.dart';
import 'weekend_strip.dart';

/// The weekend job: five bigger sheets, played in order, open from Friday to
/// Sunday. Finishing weekends earns two themes that are not sold.
class WeekendScreen extends StatefulWidget {
  const WeekendScreen({super.key, this.now});

  /// Overridable clock for tests.
  final DateTime? now;

  @override
  State<WeekendScreen> createState() => _WeekendScreenState();
}

class _WeekendScreenState extends State<WeekendScreen> {
  @override
  void initState() {
    super.initState();
    final friday = WeekendSheets.fridayOf(widget.now ?? DateTime.now());
    RetentionEvents.of(context.read<AnalyticsPort>()).weekendJob(
      stage: 'opened',
      sheets: friday == null ? 0 : context.read<ProgressCubit>().state.weekendProgress(DailySheets.dateKey(friday)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final progress = context.watch<ProgressCubit>().state;
    final reduced = context.watch<SettingsCubit>().state.reducedMotion;
    final friday = WeekendSheets.fridayOf(widget.now ?? DateTime.now());
    int? next;
    if (friday != null) {
      for (var n = 1; n <= WeekendSheets.count && next == null; n++) {
        if (!progress.weekendDone.contains(WeekendSheets.idFor(friday, n))) next = n;
      }
    }
    final finished = progress.weekendsFinished;
    final body = BpType.monoBody.copyWith(fontSize: 11, height: 1.6, color: BpColor.textSecondary);

    return BpScreenScaffold(
      caption: l.weekendCaption,
      title: l.weekendTitle,
      trailing: BpCoinChip(coins: progress.coins, height: 40),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(BpSpace.screen, 16, BpSpace.screen, bpBottom(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.weekendBody(Rewards.weekendBonus), style: body),
            if (friday != null) ...[
              const SizedBox(height: 16),
              BpTickStrip(states: weekendTicks(next == null ? WeekendSheets.count : next - 1), height: 12, gap: 5),
            ],
            const SizedBox(height: 16),
            if (friday != null && next != null) ...[
              BpFramedSheet(
                key: ValueKey(next),
                level: context.read<LevelRepository>().weekend(friday, next),
                theme: Cosmetics.resolve(progress.equippedTheme),
                reduced: reduced,
                reward: Rewards.weekendSheet,
              ),
              const SizedBox(height: 18),
              BpPrimaryButton(
                height: 60,
                shadow: BpSize.hardShadowLarge,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                onPressed: () => context.push(AppRoutes.weekendPlayPath(next!)),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.weekendStart(next, WeekendSheets.count),
                        style: BpType.button.copyWith(fontSize: 18, color: BpColor.ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const BpMirrorRtl(child: Icon(Symbols.arrow_forward_sharp, size: 26)),
                  ],
                ),
              ),
            ] else
              BpOutlined(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      friday == null ? Symbols.event_sharp : Symbols.check_sharp,
                      size: 24,
                      color: friday == null ? BpColor.line : BpColor.success,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        friday == null ? l.weekendClosed : l.weekendDone,
                        style: BpType.body.copyWith(height: 1.35, color: BpColor.line),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 22),
            for (final t in Cosmetics.themes)
              if (t.weekends case final goal?) ...[
                _ThemeGoal(
                  theme: t,
                  name: l.themeName(t),
                  status: progress.unlocked.contains(t.id)
                      ? l.owned
                      : l.weekendThemeGoal(finished > goal ? goal : finished, goal),
                  owned: progress.unlocked.contains(t.id),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _ThemeGoal extends StatelessWidget {
  const _ThemeGoal({required this.theme, required this.name, required this.status, required this.owned});

  final BoardTheme theme;
  final String name;
  final String status;
  final bool owned;

  @override
  Widget build(BuildContext context) => BpOutlined(
    color: owned ? BpColor.lineDefault : BpColor.lineMuted,
    fill: BpColor.card,
    child: Row(
      children: [
        ThemeSwatch(theme: theme, size: 84, height: 64),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: BpType.button.copyWith(fontSize: 14, color: BpColor.line)),
              const SizedBox(height: 4),
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BpType.caption.copyWith(color: owned ? BpColor.success : BpColor.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
      ],
    ),
  );
}
