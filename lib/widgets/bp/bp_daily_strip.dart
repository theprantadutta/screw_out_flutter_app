import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/generator/daily.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/content_l10n.dart';
import '../../services/progress_service.dart';
import 'bp_buttons.dart';
import 'bp_directional.dart';
import 'bp_grid.dart';

/// Today's daily sheet as a drawing-list row: calendar tile, sheet code and
/// title, then the streak (or the reward while there is none). Used on Home
/// and on the result card. Purely an entry point: it never nags, and once
/// today's sheet is done it only says so.
class BpDailyStrip extends StatefulWidget {
  const BpDailyStrip({
    super.key,
    required this.date,
    required this.streak,
    required this.done,
    required this.onPressed,
    this.showBody = false,
  });

  final DateTime date;

  /// Current streak in days; 0 = none.
  final int streak;

  /// Today's sheet is already finished.
  final bool done;
  final VoidCallback onPressed;

  /// Adds a line under the title (what the daily is, or the streak).
  final bool showBody;

  static const height = 58.0;

  @override
  State<BpDailyStrip> createState() => _BpDailyStripState();
}

class _BpDailyStripState extends State<BpDailyStrip> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final code = DailySheets.codeFor(widget.date);
    final title = l.sheetTitle(DailySheets.titleFor(widget.date));
    final streak = widget.streak;
    final streakText = streak > 0 ? l.dailyStreakDays(streak) : null;
    final body = streakText ?? l.dailyInviteBody;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: [l.dailySheet, code, title, if (widget.done) l.dailyCompleted, ?streakText].join(', '),
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          bpUiTick?.call();
          widget.onPressed();
        },
        child: BpOutlined(
          fill: _down ? BpColor.pressFill : BpColor.sheet,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: BpDailyStrip.height - 16),
            child: Row(
              children: [
                BpDayTile(day: widget.date.day, done: widget.done),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l.dailySheet} · $code',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BpType.caption.copyWith(fontSize: 9, letterSpacing: .9, color: BpColor.textMuted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.done && !widget.showBody ? l.dailyCompleted : title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: widget.done && !widget.showBody
                            ? BpType.monoBody.copyWith(fontSize: 11, height: 1.4, color: BpColor.success)
                            : BpType.button.copyWith(height: 1.2, color: BpColor.line),
                      ),
                      if (widget.showBody) ...[
                        const SizedBox(height: 3),
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: BpType.monoBody.copyWith(fontSize: 11, height: 1.35, color: BpColor.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                BpDailyMark(streak: streak, done: widget.done),
                const SizedBox(width: 8),
                const BpMirrorRtl(child: Icon(Symbols.arrow_forward_sharp, size: 20, color: BpColor.line)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The streak as a flame and a number, or the coin reward while there is no
/// streak; nothing once the day is done without one.
class BpDailyMark extends StatelessWidget {
  const BpDailyMark({super.key, required this.streak, required this.done});

  final int streak;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final style = BpType.label.copyWith(
      letterSpacing: 0,
      color: BpColor.action,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (streak == 0) {
      return done ? const SizedBox.shrink() : Text('+${Rewards.daily}\u00a0¢', style: style);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Symbols.local_fire_department_sharp, size: 16, color: BpColor.action),
        const SizedBox(width: 3),
        Text('$streak', style: style),
      ],
    );
  }
}

/// A tear-off calendar leaf in line work: yellow binding while today's sheet
/// is open, a check once it is done.
class BpDayTile extends StatelessWidget {
  const BpDayTile({super.key, required this.day, required this.done, this.size = 40});

  final int day;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: BpOutlined(
      color: BpColor.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: size * .18, color: done ? BpColor.line : BpColor.action),
          Expanded(
            child: Center(
              child: done
                  ? Icon(Symbols.check_sharp, size: size * .5, weight: 700, color: BpColor.success)
                  : Text(
                      '$day',
                      textScaler: TextScaler.noScaling,
                      style: BpType.title.copyWith(
                        fontSize: size * .42,
                        height: 1,
                        color: BpColor.line,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
