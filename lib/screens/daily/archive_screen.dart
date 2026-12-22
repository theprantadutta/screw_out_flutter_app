import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/generator/daily.dart';
import '../../l10n/app_locales.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/premium/premium_cubit.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../router/routes.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/daily_archive.dart';
import '../../services/ports.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_directional.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';

/// Past daily sheets, one month at a time. The last week is open to
/// everyone; Pro opens the rest.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key, this.now});

  /// Overridable clock for tests.
  final DateTime? now;

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  late final DateTime _today = widget.now ?? DateTime.now();

  /// Opens on yesterday's month: on the 1st, this month has no past sheet.
  late DateTime _month = DateTime(_today.year, _today.month, _today.day - 1);

  @override
  void initState() {
    super.initState();
    RetentionEvents.of(context.read<AnalyticsPort>()).dailyArchive(stage: 'opened');
  }

  void _step(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  void _open(DateTime day, {required bool isPro}) {
    if (DailyArchive.canPlay(day, _today, isPro: isPro)) {
      context.push(AppRoutes.archivePlayPath(DailySheets.dateKey(day)));
    } else {
      RetentionEvents.of(context.read<AnalyticsPort>()).dailyArchive(stage: 'locked_tap');
      context.push(AppRoutes.proPath('archive'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = intlLocaleName(Localizations.localeOf(context));
    final progress = context.watch<ProgressCubit>().state;
    final isPro = context.watch<PremiumCubit>().state.isPro;
    final first = DateTime(_month.year, _month.month);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    bool done(DateTime d) {
      final key = DailySheets.dateKey(d);
      return progress.dailyDone.contains(key) || progress.archiveDone.contains(key);
    }

    final past = [
      for (var i = 0; i < days; i++)
        if (DailyArchive.contains(DateTime(first.year, first.month, i + 1), _today)) DateTime(first.year, first.month, i + 1),
    ];
    final canGoBack = first.isAfter(DailyArchive.first);
    final canGoOn = DateTime(first.year, first.month + 1).isBefore(DateTime(_today.year, _today.month, _today.day));
    final lead = first.weekday - 1;

    return BpScreenScaffold(
      caption: l.dailySheet,
      title: l.archiveTitle,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(BpSpace.screen, 22, BpSpace.screen, bpBottom(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                BpIconButton(
                  icon: const BpMirrorRtl(child: Icon(Symbols.chevron_left_sharp)),
                  semanticLabel: l.previousMonth,
                  onPressed: canGoBack ? () => _step(-1) : null,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        DateFormat.yMMMM(locale).format(first),
                        textAlign: TextAlign.center,
                        style: BpType.cardTitle.copyWith(color: BpColor.line),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l.archiveDone(past.where(done).length, past.length),
                        textAlign: TextAlign.center,
                        style: BpType.caption.copyWith(color: BpColor.textMuted),
                      ),
                    ],
                  ),
                ),
                BpIconButton(
                  icon: const BpMirrorRtl(child: Icon(Symbols.chevron_right_sharp)),
                  semanticLabel: l.nextMonth,
                  onPressed: canGoOn ? () => _step(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Text(
                      // 2026-01-05 was a Monday.
                      DateFormat('EEEEE', locale).format(DateTime(2026, 1, 5 + i)),
                      textAlign: TextAlign.center,
                      style: BpType.caption.copyWith(letterSpacing: 0, color: BpColor.textMuted),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var row = 0; row * 7 < lead + days; row++)
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: () {
                        final n = row * 7 + col - lead + 1;
                        if (n < 1 || n > days) return const SizedBox(height: 48);
                        final day = DateTime(first.year, first.month, n);
                        final inArchive = DailyArchive.contains(day, _today);
                        return _DayCell(
                          day: day,
                          locale: locale,
                          done: inArchive && done(day),
                          open: DailyArchive.canPlay(day, _today, isPro: isPro),
                          onTap: inArchive ? () => _open(day, isPro: isPro) : null,
                        );
                      }(),
                    ),
                ],
              ),
            const SizedBox(height: 20),
            Text(
              isPro ? l.archiveNotePro : l.archiveNote(DailyArchive.freeDays),
              style: BpType.monoBody.copyWith(fontSize: 11, height: 1.6, color: BpColor.textSecondary),
            ),
            if (!isPro) ...[
              const SizedBox(height: 16),
              BpOutlineButton(
                height: 50,
                color: BpColor.action,
                textColor: BpColor.action,
                onPressed: () => context.push(AppRoutes.proPath('archive')),
                child: Text(l.seePro),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Done: solid white with a check. Open: outlined. Needs Pro: dashed with a
/// small lock. Today and later: just the number.
class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.locale, required this.done, required this.open, required this.onTap});

  final DateTime day;
  final String locale;
  final bool done;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locked = onTap != null && !open;
    Text number(Color color) => Text(
      '${day.day}',
      textScaler: TextScaler.noScaling,
      style: BpType.label.copyWith(fontSize: 12, letterSpacing: 0, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
    );
    final Widget box;
    if (onTap == null) {
      box = Center(child: number(BpColor.lineFaint));
    } else if (done) {
      box = const ColoredBox(
        color: BpColor.line,
        child: Center(child: Icon(Symbols.check_sharp, size: 20, weight: 700, color: BpColor.sheet)),
      );
    } else {
      box = CustomPaint(
        foregroundPainter: BpBorderPainter(color: locked ? BpColor.lineFaint : BpColor.line, dashed: locked),
        child: Stack(
          alignment: Alignment.center,
          children: [
            number(locked ? BpColor.textMuted : BpColor.line),
            if (locked)
              const PositionedDirectional(
                end: 3,
                bottom: 3,
                child: Icon(Symbols.lock_sharp, size: 10, color: BpColor.lineMuted),
              ),
          ],
        ),
      );
    }
    return Semantics(
      button: onTap != null,
      excludeSemantics: true,
      label: [
        DateFormat.MMMMd(locale).format(day),
        if (done) l.dailyWeekDone,
        if (locked) l.archiveLocked,
      ].join(', '),
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                bpUiTick?.call();
                onTap!();
              },
        child: SizedBox(
          height: 48,
          child: Center(child: SizedBox.square(dimension: 38, child: box)),
        ),
      ),
    );
  }
}
