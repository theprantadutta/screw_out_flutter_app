import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../services/league_service.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_directional.dart';
import '../../widgets/bp/bp_grid.dart';
import 'league_tier_mark.dart';

/// The way into the league from the leaderboards: your tier and place, or
/// the one thing to do next. Nothing at all when the server has no leagues
/// or can't be reached (the board below already says so).
class LeagueStrip extends StatelessWidget {
  const LeagueStrip({super.key, required this.fetch, required this.onTap});

  final LeagueFetch? fetch;
  final VoidCallback onTap;

  static bool visibleFor(LeagueFetch? f) =>
      f != null && (f.access == LeagueAccess.ready || f.access == LeagueAccess.signedOut);

  @override
  Widget build(BuildContext context) {
    final f = fetch;
    if (f == null || !visibleFor(f)) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final league = f.league;
    final hasResult = league?.result != null;
    final me = league?.group?.me;
    final status = switch (league?.status) {
      _ when hasResult => l.leagueStripResult,
      null => l.leagueStripSignIn,
      LeagueStatus.settling => l.leagueStripSettling,
      LeagueStatus.active when me != null => '#${me.rank} ${l.boardOfPlayers(league!.group!.size)}',
      _ => l.leagueStripJoin,
    };
    final tier = league?.tier ?? LeagueTier.sketch;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          bpUiTick?.call();
          onTap();
        },
        child: BpOutlined(
          color: hasResult ? BpColor.action : BpColor.lineDefault,
          fill: BpColor.card,
          padding: const EdgeInsetsDirectional.fromSTEB(10, 9, 8, 9),
          child: Row(
            children: [
              LeagueTierMark(tier: tier, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      league == null ? l.leagueCaption : '${l.leagueCaption} · ${leagueTierName(l, tier)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BpType.caption.copyWith(color: BpColor.textMuted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BpType.label.copyWith(color: hasResult ? BpColor.action : BpColor.line),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const BpMirrorRtl(child: Icon(Symbols.chevron_right_sharp, size: 22, color: BpColor.lineDefault)),
            ],
          ),
        ),
      ),
    );
  }
}
