import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/auth/auth_cubit.dart';
import '../../router/routes.dart';
import '../../services/leaderboard_service.dart';
import '../../services/league_service.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_fit.dart';
import '../../widgets/bp/bp_screen.dart';
import '../../widgets/sign_in_buttons.dart';
import '../../widgets/sync_notices.dart';
import '../league/league_strip.dart';
import 'board_widgets.dart';

/// Leaderboards: SHEETS · DAILY · STREAK. Kept deliberately simple - one
/// list, your row highlighted, your standing pinned at the bottom.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, this.initial = Board.sheets, this.today});

  final Board initial;

  /// Overridable clock for tests.
  final DateTime? today;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late Board _board = widget.initial;
  final Map<Board, BoardPage?> _pages = {};
  final Set<Board> _loading = {};
  final Set<Board> _failed = {};

  /// Null until the server answered; the strip stays out of the way then.
  LeagueFetch? _league;

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load(_board);
    _loadLeague();
  }

  Future<void> _loadLeague() async {
    final next = await context.read<LeaguePort>().fetch();
    if (!mounted) return;
    if (next.access == LeagueAccess.offline && _league != null) return; // keep what is shown
    setState(() => _league = next);
  }

  Future<void> _openLeague() async {
    await context.push(AppRoutes.league);
    if (mounted) await _loadLeague();
  }

  Future<void> _load(Board board, {bool force = false}) async {
    if (!force && (_pages.containsKey(board) || _loading.contains(board))) return;
    setState(() {
      _loading.add(board);
      _failed.remove(board);
    });
    final signedIn = !context.read<AuthCubit>().state.isGuest;
    final page = await context.read<LeaderboardPort>().fetch(board, today: _today, signedIn: signedIn);
    if (!mounted) return;
    setState(() {
      _loading.remove(board);
      if (page == null) {
        _failed.add(board);
      } else {
        _pages[board] = page;
      }
    });
  }

  void _select(Board b) {
    setState(() => _board = b);
    _load(b);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final page = _pages[_board];
    final auth = context.watch<AuthCubit>().state;
    return BpScreenScaffold(
      title: l.leaderboardTitle,
      caption: l.leaderboardCaption,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          if (LeagueStrip.visibleFor(_league))
            Padding(
              padding: const EdgeInsets.fromLTRB(BpSpace.screen, 0, BpSpace.screen, 12),
              child: LeagueStrip(fetch: _league, onTap: _openLeague),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BpSpace.screen),
            child: _Tabs(
              selected: _board,
              labels: {Board.sheets: l.boardSheets, Board.weekly: l.boardWeekly, Board.daily: l.boardDaily, Board.streak: l.boardStreak},
              onSelect: _select,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BpSpace.screen),
            child: Text(_subtitle(l), style: BpType.caption.copyWith(color: BpColor.textMuted)),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              color: BpColor.ink,
              backgroundColor: BpColor.action,
              onRefresh: () async {
                unawaited(_loadLeague());
                await _load(_board, force: true);
              },
              child: _body(l, page),
            ),
          ),
          _MeBar(page: page, guest: auth.isGuest, loading: _loading.contains(_board)),
        ],
      ),
    );
  }

  String _subtitle(AppLocalizations l) => switch (_board) {
    Board.sheets => l.boardSheetsHint,
    Board.weekly => l.boardWeeklyHint,
    Board.daily => l.boardDailyHint,
    Board.streak => l.boardStreakHint,
  };

  Widget _body(AppLocalizations l, BoardPage? page) {
    final pad = const EdgeInsets.symmetric(horizontal: BpSpace.screen);
    if (page == null && _failed.contains(_board)) {
      return ListView(
        padding: pad,
        children: [
          const SizedBox(height: 40),
          BoardMessage(icon: Symbols.cloud_off_sharp, text: l.boardOffline),
          const SizedBox(height: 16),
          BpOutlineButton(onPressed: () => _load(_board, force: true), child: Text(l.tryAgainCaps, style: BpType.monoSmallButton)),
        ],
      );
    }
    if (page == null) {
      // Static skeleton rows (no shimmer - nothing loops while you wait).
      return ListView(
        padding: pad,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (var i = 0; i < 8; i++) const BoardSkeletonRow()],
      );
    }
    if (page.entries.isEmpty) {
      return ListView(
        padding: pad,
        children: [const SizedBox(height: 40), BoardMessage(icon: Symbols.flag_sharp, text: l.boardEmpty)],
      );
    }
    return ListView.builder(
      padding: pad.copyWith(bottom: 12),
      itemCount: page.entries.length,
      itemBuilder: (context, i) => _Row(entry: page.entries[i], board: _board),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.labels, required this.onSelect});

  final Board selected;
  final Map<Board, String> labels;
  final ValueChanged<Board> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final b in Board.values) ...[
        if (b != Board.values.first) const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            button: true,
            selected: b == selected,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (b != selected) {
                  bpUiTick?.call();
                  onSelect(b);
                }
              },
              child: AnimatedContainer(
                duration: BpMotion.feedback,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: b == selected ? BpColor.line : BpColor.transparent,
                  border: Border.all(color: b == selected ? BpColor.line : BpColor.lineMuted, width: BpSize.stroke),
                ),
                child: BpShrinkToFit(
                  child: Text(
                    labels[b]!,
                    style: BpType.label.copyWith(color: b == selected ? BpColor.sheet : BpColor.textSecondary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

String _time(int ms) {
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.board});

  final BoardEntry entry;
  final Board board;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (value, detail) = switch (board) {
      Board.sheets || Board.weekly => ('${entry.levelsCleared}', l.boardMastered(entry.mastered)),
      Board.daily => ('${entry.moves}', l.boardMovesDetail(entry.moves, _time(entry.timeMs))),
      Board.streak => ('${entry.currentStreak}', l.boardDaysDetail(entry.currentStreak, entry.bestStreak)),
    };
    return BoardRow(rank: entry.rank, username: entry.username, isMe: entry.isMe, value: value, detail: detail);
  }
}

/// Your standing, pinned under the list. Guests get one clear way in.
class _MeBar extends StatelessWidget {
  const _MeBar({required this.page, required this.guest, required this.loading});

  final BoardPage? page;
  final bool guest;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final bottom = bpBottom(context, 16);
    Widget shell(Widget child) => Container(
      padding: EdgeInsets.fromLTRB(BpSpace.screen, 12, BpSpace.screen, bottom),
      decoration: const BoxDecoration(
        color: BpColor.card,
        border: Border(top: BorderSide(color: BpColor.lineDefault, width: BpSize.stroke)),
      ),
      child: child,
    );
    if (guest) {
      final auth = context.read<AuthCubit>();
      return shell(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.boardGuest, style: BpType.monoBody.copyWith(color: BpColor.textSecondary)),
            const SizedBox(height: 10),
            // Google, Apple (iOS / macOS, Guideline 4.8) and email.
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
    final me = page?.me;
    if (page == null || loading) return shell(const SizedBox(height: 40));
    return shell(
      Row(
        children: [
          Text(l.boardYourRank, style: BpType.label.copyWith(color: BpColor.textMuted)),
          const Spacer(),
          if (me == null)
            Text(l.boardNotRanked, style: BpType.monoBody.copyWith(color: BpColor.textSecondary))
          else ...[
            Text('#${me.rank}', style: BpType.statValue.copyWith(fontSize: 22, color: BpColor.action)),
            const SizedBox(width: 8),
            Text(l.boardOfPlayers(page!.totalPlayers), style: BpType.caption.copyWith(color: BpColor.textMuted)),
          ],
        ],
      ),
    );
  }
}
