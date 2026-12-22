import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/auth/auth_cubit.dart';
import '../../router/routes.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/league_service.dart';
import '../../services/ports.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_fit.dart';
import '../../widgets/bp/bp_screen.dart';
import '../../widgets/sign_in_buttons.dart';
import '../../widgets/sync_notices.dart';
import '../leaderboard/board_widgets.dart';
import 'league_result_sheet.dart';
import 'league_strip.dart';
import 'league_tier_mark.dart';

/// The weekly league: the ladder, this week's group with its move-up and
/// move-down lines, the time left and your place. A finished week opens its
/// result on top.
class LeagueScreen extends StatefulWidget {
  const LeagueScreen({super.key});

  @override
  State<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends State<LeagueScreen> {
  late final RetentionEvents _events = RetentionEvents.of(context.read<AnalyticsPort>());
  StreamSubscription<AuthState>? _auth;
  LeagueFetch? _fetch;
  bool _loading = false;
  bool _viewed = false;
  bool _resultOpen = false;

  @override
  void initState() {
    super.initState();
    // Signing in from here (or a session arriving late) fills the screen.
    _auth = context.read<AuthCubit>().stream.map((s) => s).distinct((a, b) => a.isGuest == b.isGuest).listen((s) {
      if (!s.isGuest) _load();
    });
    _load(showResult: true);
  }

  @override
  void dispose() {
    _auth?.cancel();
    super.dispose();
  }

  Future<void> _load({bool showResult = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    final next = await context.read<LeaguePort>().fetch();
    if (!mounted) return;
    setState(() {
      _loading = false;
      // A refresh that fails keeps what is on screen.
      if (next.access != LeagueAccess.offline || _fetch?.league == null) _fetch = next;
    });
    final league = next.league;
    if (!_viewed) {
      _viewed = true;
      _events.leagueViewed(
        status: league?.status.name ?? next.access.name,
        tier: league?.tier.number,
        rank: league?.group?.me?.rank,
        groupSize: league?.group?.size,
      );
    }
    if (showResult && league?.result != null) await _openResult(league!.result!);
  }

  Future<void> _openResult(LeagueResult r) async {
    if (_resultOpen) return;
    _resultOpen = true;
    _events.leagueResultShown(
      outcome: r.outcome.name,
      tier: r.tierAfter.number,
      rank: r.rank,
      groupSize: r.groupSize,
      prizeCoins: r.totalCoins,
    );
    final coins = await showLeagueResultSheet(context, r);
    _resultOpen = false;
    if (coins == null || !mounted) return;
    _events.leagueResultCollected(outcome: r.outcome.name, prizeCoins: coins);
    if (coins > 0) {
      showBpToast(context, AppLocalizations.of(context).leagueCollected(coins), kind: BpToastKind.success);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = _fetch;
    final guest = context.watch<AuthCubit>().state.isGuest;
    final signedOut = f?.access == LeagueAccess.signedOut && guest;
    final me = f?.league?.group?.me;
    return BpScreenScaffold(
      title: l.leagueTitle,
      caption: l.leagueCaption,
      trailing: f?.league == null
          ? null
          : Text(
              _timeLeft(l, f!.league!.timeLeft),
              style: BpType.label.copyWith(
                color: BpColor.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RefreshIndicator(
              color: BpColor.ink,
              backgroundColor: BpColor.action,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(BpSpace.screen, 16, BpSpace.screen, 12),
                children: _content(l, f, guest),
              ),
            ),
          ),
          if (signedOut) _SignInBar(text: l.leagueGuest) else if (me != null) _PlaceBar(me: me, size: f!.league!.group!.size),
        ],
      ),
    );
  }

  static String _timeLeft(AppLocalizations l, Duration d) => d.inHours >= 24
      ? l.leagueLeftDays(d.inDays, d.inHours % 24)
      : l.leagueLeftHours(d.inHours, d.inMinutes % 60);

  List<Widget> _content(AppLocalizations l, LeagueFetch? f, bool guest) {
    // Also right after signing in, while the league loads.
    final signingIn = f?.access == LeagueAccess.signedOut && !guest && _loading;
    if (f == null || signingIn) return [for (var i = 0; i < 8; i++) const BoardSkeletonRow()];
    final league = f.league;
    if (league == null) {
      if (f.access == LeagueAccess.signedOut && guest) return _intro(l, LeagueTier.sketch);
      return [
        const SizedBox(height: 40),
        BoardMessage(icon: Symbols.cloud_off_sharp, text: l.boardOffline),
        const SizedBox(height: 16),
        BpOutlineButton(onPressed: _loading ? null : _load, child: Text(l.tryAgainCaps, style: BpType.monoSmallButton)),
      ];
    }
    final group = league.group;
    return [
      if (league.result != null) ...[
        LeagueStrip(fetch: f, onTap: () => _openResult(league.result!)),
        const SizedBox(height: 16),
      ],
      ..._intro(l, league.tier),
      const SizedBox(height: 18),
      if (league.status == LeagueStatus.settling)
        BoardMessage(icon: Symbols.schedule_sharp, text: l.leagueSettling)
      else if (league.status == LeagueStatus.notJoined || group == null) ...[
        BoardMessage(icon: Symbols.flag_sharp, text: l.leagueNotJoined),
        const SizedBox(height: 16),
        BpPrimaryButton(
          onPressed: () => context.push(AppRoutes.campaign),
          child: Text(l.leaguePlay, style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
        ),
      ] else ...[
        ..._rows(l, group, league.tier),
        if (group.size == 1) ...[
          const SizedBox(height: 14),
          Text(l.leagueSolo, style: BpType.monoBody.copyWith(color: BpColor.textSecondary)),
        ],
      ],
    ];
  }

  List<Widget> _intro(AppLocalizations l, LeagueTier tier) => [
    LeagueLadder(tier: tier),
    const SizedBox(height: 12),
    Text(leagueTierName(l, tier), style: BpType.title.copyWith(color: BpColor.line)),
    const SizedBox(height: 4),
    Text(l.leagueHowTo, style: BpType.monoBody.copyWith(color: BpColor.textMuted)),
  ];

  /// The group, with a dashed line under the places that move up and one
  /// above the places that move down. A line nobody here can cross (the top
  /// or bottom of the ladder) is left out.
  List<Widget> _rows(AppLocalizations l, LeagueGroup g, LeagueTier mine) {
    final up = g.entries.any((e) => e.outcome == LeagueOutcome.promoted) ? g.promotedPlaces : 0;
    final down = g.entries.any((e) => e.outcome == LeagueOutcome.relegated) ? g.relegatedPlaces : 0;
    return [
      for (var i = 0; i < g.entries.length; i++) ...[
        if (down > 0 && i == g.size - down) _ZoneLine(label: l.leagueZoneDown, up: false),
        BoardRow(
          rank: g.entries[i].rank,
          username: g.entries[i].username,
          isMe: g.entries[i].isMe,
          value: '${g.entries[i].sheets}',
          detail: l.boardMastered(g.entries[i].mastered),
          trailing: _extras(l, g.entries[i], mine),
        ),
        if (up > 0 && i == up - 1) _ZoneLine(label: l.leagueZoneUp, up: true),
      ],
    ];
  }
}

/// Beside a name: the member's own tier when a small group mixes tiers, and
/// the prize of a paid place.
Widget? _extras(AppLocalizations l, LeagueEntry e, LeagueTier mine) {
  if (e.tier == mine && e.prizeCoins == 0) return null;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (e.tier != mine)
        Semantics(
          label: leagueTierName(l, e.tier),
          child: LeagueTierMark(tier: e.tier, size: 22, color: BpColor.lineDefault),
        ),
      if (e.tier != mine && e.prizeCoins > 0) const SizedBox(width: 8),
      if (e.prizeCoins > 0) _Prize(coins: e.prizeCoins),
    ],
  );
}

/// What a place wins if the week ended now.
class _Prize extends StatelessWidget {
  const _Prize({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const BpCoinGlyph(size: 10),
      const SizedBox(width: 5),
      Text('$coins', style: BpType.coin.copyWith(fontSize: 11, color: BpColor.textSecondary)),
    ],
  );
}

class _ZoneLine extends StatelessWidget {
  const _ZoneLine({required this.label, required this.up});

  final String label;
  final bool up;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 8),
    child: Row(
      children: [
        const Expanded(child: SizedBox(height: 1, child: CustomPaint(painter: _DashPainter()))),
        const SizedBox(width: 8),
        Icon(up ? Symbols.arrow_upward_sharp : Symbols.arrow_downward_sharp, size: 13, color: BpColor.lineDefault),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: BpShrinkToFit(child: Text(label, style: BpType.caption.copyWith(color: BpColor.textSecondary))),
        ),
        const SizedBox(width: 8),
        const Expanded(child: SizedBox(height: 1, child: CustomPaint(painter: _DashPainter()))),
      ],
    ),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) => paintBoardLine(canvas, size, BpColor.lineDashed);

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

Widget _bar(BuildContext context, Widget child) => Container(
  padding: EdgeInsets.fromLTRB(BpSpace.screen, 12, BpSpace.screen, bpBottom(context, 16)),
  decoration: const BoxDecoration(
    color: BpColor.card,
    border: Border(top: BorderSide(color: BpColor.lineDefault, width: BpSize.stroke)),
  ),
  child: child,
);

class _PlaceBar extends StatelessWidget {
  const _PlaceBar({required this.me, required this.size});

  final LeagueEntry me;
  final int size;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _bar(
      context,
      Row(
        children: [
          Expanded(
            child: Text(
              l.boardYourRank,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BpType.label.copyWith(color: BpColor.textMuted),
            ),
          ),
          Text('#${me.rank}', style: BpType.statValue.copyWith(fontSize: 22, color: BpColor.action)),
          const SizedBox(width: 8),
          Text(l.boardOfPlayers(size), style: BpType.caption.copyWith(color: BpColor.textMuted)),
        ],
      ),
    );
  }
}

class _SignInBar extends StatelessWidget {
  const _SignInBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthCubit>();
    return _bar(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: BpType.monoBody.copyWith(color: BpColor.textSecondary)),
          const SizedBox(height: 10),
          SignInButtons(
            height: 48,
            primaryGoogle: true,
            onResult: (ok) {
              if (context.mounted) showSignInResult(context, auth, ok);
            },
          ),
        ],
      ),
    );
  }
}
