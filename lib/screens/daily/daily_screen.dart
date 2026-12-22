import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/generator/daily.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_locales.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../presentation/bloc/settings/settings_cubit.dart';
import '../../router/routes.dart';
import '../../services/cosmetics.dart';
import '../../services/level_repository.dart';
import '../../services/progress_service.dart';
import '../../services/share_result.dart';
import '../../services/streak_saver.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_directional.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_framed_sheet.dart';
import '../../widgets/bp/bp_screen.dart';
import '../weekend/weekend_strip.dart';
import 'streak_saver_card.dart';

/// 06 - Daily sheet. Same sheet for everyone (date seed), works offline.
class DailyScreen extends StatelessWidget {
  const DailyScreen({super.key, this.now});

  /// Overridable clock for tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = intlLocaleName(Localizations.localeOf(context));
    final today = now ?? DateTime.now();
    final repo = context.read<LevelRepository>();
    final progress = context.watch<ProgressCubit>().state;
    final reduced = context.watch<SettingsCubit>().state.reducedMotion;
    final level = repo.daily(today);
    final key = DailySheets.dateKey(today);
    final done = progress.dailyDone.contains(key);
    final streak = progress.streakOn(today);
    final saveable = StreakSaver.offer(progress, today);
    final theme = Cosmetics.resolve(progress.equippedTheme);

    return BpScreenScaffold(
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.dailySheet, style: BpType.label.copyWith(letterSpacing: 1.1, color: BpColor.textSecondary)),
          const SizedBox(width: 12),
          BpIconButton(
            size: 44,
            iconSize: 22,
            icon: const Icon(Symbols.leaderboard_sharp),
            semanticLabel: l.todaysBoard,
            onPressed: () => context.push('${AppRoutes.leaderboard}?board=daily'),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(BpSpace.screen, 14, BpSpace.screen, bpBottom(context)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 14 - bpBottom(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BpCaption(
                            '${DateFormat('EEEE', locale).format(today).toUpperCase()} · ${today.year}',
                            size: 11,
                            spacing: .12,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('d MMM', locale).format(today),
                            style: BpType.hero.copyWith(fontSize: 52, letterSpacing: -2.08, color: BpColor.line, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(DailySheets.codeFor(today), style: BpType.label.copyWith(letterSpacing: .88, color: BpColor.action)),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _WeekStrip(today: today, done: progress.dailyDone, saved: progress.savedDays, locale: locale),
                if (saveable != null) ...[
                  const SizedBox(height: 16),
                  StreakSaverCard(streak: saveable, today: today),
                ],
                const SizedBox(height: 20),
                BpFramedSheet(level: level, theme: theme, reduced: reduced, reward: Rewards.daily),
                const SizedBox(height: 18),
                Text(l.dailyBody(streak), style: BpType.monoBody.copyWith(fontSize: 11, height: 1.6, color: BpColor.textSecondary)),
                const SizedBox(height: 28),
                if (done) ...[
                  Text(l.dailyCompleted, textAlign: TextAlign.center, style: BpType.label.copyWith(color: BpColor.success)),
                  const SizedBox(height: 12),
                ],
                BpPrimaryButton(
                  height: 60,
                  shadow: BpSize.hardShadowLarge,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  onPressed: () => context.push(AppRoutes.dailyPlay),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          done ? l.replayDaily : l.startDaily,
                          style: BpType.button.copyWith(fontSize: 18, color: BpColor.ink),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const BpMirrorRtl(child: Icon(Symbols.arrow_forward_sharp, size: 26)),
                    ],
                  ),
                ),
                if (done) ...[
                  const SizedBox(height: 10),
                  Builder(
                    builder: (b) => BpOutlineButton(
                      height: 50,
                      onPressed: () async {
                        final origin = shareOriginOf(b);
                        final result = await context.read<ProgressService>().dailyResult(key);
                        if (result == null) return;
                        await shareText(
                          dailyShareText(
                            l,
                            code: level.code,
                            moves: result.moves,
                            time: result.time,
                            mastered: false,
                            streak: streak,
                          ),
                          origin: origin,
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Symbols.ios_share_sharp, size: 18),
                          const SizedBox(width: 8),
                          Text(l.shareResult, style: BpType.body.copyWith(fontSize: 14, color: BpColor.line)),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                BpOutlineButton(
                  height: 50,
                  onPressed: () => context.push(AppRoutes.archive),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.calendar_month_sharp, size: 18),
                      const SizedBox(width: 8),
                      Text(l.archiveTitle, style: BpType.body.copyWith(fontSize: 14, color: BpColor.line)),
                    ],
                  ),
                ),
                if (WeekendStrip.openOn(today)) ...[
                  const SizedBox(height: 10),
                  WeekendStrip(now: today),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.today, required this.done, required this.saved, required this.locale});

  final DateTime today;
  final Set<int> done;

  /// Missed days covered by a streak saver.
  final Set<int> saved;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final day = DateTime(today.year, today.month, today.day);
    final monday = DateTime(day.year, day.month, day.day - day.weekday + 1);
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Builder(
              builder: (context) {
                final d = DateTime(monday.year, monday.month, monday.day + i);
                final isDone = done.contains(DailySheets.dateKey(d));
                final isToday = d == day;
                final future = d.isAfter(day);
                Widget box;
                if (isDone) {
                  box = Container(
                    color: BpColor.line,
                    alignment: Alignment.center,
                    child: const Icon(Symbols.check_sharp, size: 20, weight: 700, color: BpColor.sheet),
                  );
                } else if (saved.contains(DailySheets.dateKey(d))) {
                  box = const CustomPaint(
                    foregroundPainter: BpBorderPainter(color: BpColor.line),
                    child: Center(child: Icon(Symbols.local_fire_department_sharp, size: 18, color: BpColor.action)),
                  );
                } else if (isToday) {
                  box = Container(
                    color: BpColor.action,
                    alignment: Alignment.center,
                    child: Text('${d.day}', style: BpType.button.copyWith(fontSize: 14, color: BpColor.ink, fontFeatures: const [FontFeature.tabularFigures()])),
                  );
                } else {
                  box = CustomPaint(
                    foregroundPainter: BpBorderPainter(color: future ? BpColor.lineFaint : BpColor.divider, dashed: future),
                  );
                }
                return Semantics(
                  label: '${DateFormat('EEEE d', locale).format(d)}${isDone ? ', ${l.dailyWeekDone}' : ''}',
                  child: Column(
                    children: [
                      Text(DateFormat('EEEEE', locale).format(d), style: BpType.caption.copyWith(letterSpacing: 0, color: BpColor.textMuted)),
                      const SizedBox(height: 6),
                      SizedBox(width: 36, height: 36, child: box),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
