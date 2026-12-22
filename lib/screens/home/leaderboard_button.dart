import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/auth/auth_cubit.dart';
import '../../router/routes.dart';
import '../../services/league_service.dart';
import '../../widgets/bp/bp_buttons.dart';

/// Home's leaderboard button, with a small yellow mark while a weekly league
/// result is waiting to be collected.
class LeaderboardButton extends StatefulWidget {
  const LeaderboardButton({super.key});

  /// Home is rebuilt often; the server is asked this rarely.
  static const recheck = Duration(minutes: 15);

  @visibleForTesting
  static void reset() {
    _checkedAt = null;
    _waiting = false;
  }

  static DateTime? _checkedAt;
  static bool _waiting = false;

  @override
  State<LeaderboardButton> createState() => _LeaderboardButtonState();
}

class _LeaderboardButtonState extends State<LeaderboardButton> {
  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  Future<void> _check({bool force = false}) async {
    if (context.read<AuthCubit>().state.isGuest) {
      LeaderboardButton._waiting = false;
      return;
    }
    final last = LeaderboardButton._checkedAt;
    if (!force && last != null && DateTime.now().difference(last) < LeaderboardButton.recheck) return;
    LeaderboardButton._checkedAt = DateTime.now();
    final fetched = await context.read<LeaguePort>().fetch();
    if (fetched.access == LeagueAccess.offline) return;
    LeaderboardButton._waiting = fetched.league?.result != null;
    if (mounted) setState(() {});
  }

  Future<void> _open() async {
    await context.push(AppRoutes.leaderboard);
    if (mounted) await _check(force: LeaderboardButton._waiting);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final waiting = LeaderboardButton._waiting;
    return BpIconButton(
      size: 44,
      iconSize: 22,
      semanticLabel: waiting ? '${l.leaderboardTitle}, ${l.leagueStripResult}' : l.leaderboardTitle,
      onPressed: _open,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Symbols.leaderboard_sharp),
          if (waiting)
            const PositionedDirectional(top: -5, end: -5, child: ColoredBox(color: BpColor.action, child: SizedBox.square(dimension: 9))),
        ],
      ),
    );
  }
}
