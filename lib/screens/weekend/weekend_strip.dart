import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/generator/daily.dart';
import '../../game/generator/weekend.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../router/routes.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_directional.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';

/// The way into the weekend job, from Friday to Sunday: its name and five
/// ticks. Shown on Home once today's daily is done, on the daily screen and
/// above the chapters.
class WeekendStrip extends StatelessWidget {
  const WeekendStrip({super.key, required this.now});

  final DateTime now;

  static bool openOn(DateTime now) => WeekendSheets.fridayOf(now) != null;

  @override
  Widget build(BuildContext context) {
    final friday = WeekendSheets.fridayOf(now);
    if (friday == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final progress = context.watch<ProgressCubit>().state;
    final done = progress.weekendProgress(DailySheets.dateKey(friday));
    void open() => context.push(AppRoutes.weekend);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '${l.weekendTitle}, $done/${WeekendSheets.count}',
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          bpUiTick?.call();
          open();
        },
        child: BpOutlined(
          fill: BpColor.sheet,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 42),
            child: Row(
              children: [
                const Icon(Symbols.construction_sharp, size: 26, color: BpColor.action),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.weekendCaption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BpType.caption.copyWith(fontSize: 9, letterSpacing: .9, color: BpColor.textMuted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l.weekendTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BpType.button.copyWith(height: 1.2, color: BpColor.line),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 70,
                  child: BpTickStrip(states: weekendTicks(done)),
                ),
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

List<BpTick> weekendTicks(int done) => [
  for (var i = 0; i < WeekendSheets.count; i++) i < done ? BpTick.done : (i == done ? BpTick.current : BpTick.empty),
];
