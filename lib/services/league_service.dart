import 'dart:async';

import '../core/network/api_service.dart';
import '../data/database/app_database.dart';
import 'app_log.dart';
import 'sync/sync_payloads.dart';

/// The five league tiers, lowest first (API_CONTRACT §5b). The server sends
/// the number; the names are the app's own translations.
enum LeagueTier {
  sketch,
  draft,
  blueprint,
  prototype,
  masterPlan;

  /// 1-based tier number; out-of-range numbers clamp to the nearest tier.
  static LeagueTier of(int number) => values[(number - 1).clamp(0, values.length - 1)];

  int get number => index + 1;
}

/// Where a place in the group leads when the week ends.
enum LeagueOutcome {
  promoted,
  stayed,
  relegated;

  static LeagueOutcome fromWire(Object? v) => switch (v) {
    'promoted' => promoted,
    'relegated' => relegated,
    _ => stayed,
  };
}

/// `active`: in a group. `notJoined`: no new sheet cleared this week yet.
/// `settling`: the minutes after a week ends, results still being counted.
enum LeagueStatus { active, notJoined, settling }

int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

final class LeagueEntry {
  const LeagueEntry({
    required this.rank,
    required this.username,
    required this.isMe,
    required this.sheets,
    this.mastered = 0,
    this.tier = LeagueTier.sketch,
    this.outcome = LeagueOutcome.stayed,
    this.prizeCoins = 0,
  });

  factory LeagueEntry.fromJson(Map<String, dynamic> j) => LeagueEntry(
    rank: _int(j['rank']),
    username: j['username'] as String? ?? '-',
    isMe: j['is_me'] == true,
    sheets: _int(j['levels_cleared']),
    mastered: _int(j['mastered_count']),
    tier: LeagueTier.of(_int(j['tier'], 1)),
    outcome: LeagueOutcome.fromWire(j['outcome']),
    prizeCoins: _int(j['prize_coins']),
  );

  final int rank;
  final String username;
  final bool isMe;
  final int sheets;
  final int mastered;
  final LeagueTier tier;
  final LeagueOutcome outcome;

  /// What this place wins if the week ended now.
  final int prizeCoins;
}

final class LeagueGroup {
  const LeagueGroup({required this.entries, this.promotedPlaces = 0, this.relegatedPlaces = 0});

  factory LeagueGroup.fromJson(Map<String, dynamic> j) => LeagueGroup(
    promotedPlaces: _int(j['promoted_places']),
    relegatedPlaces: _int(j['relegated_places']),
    entries: [
      for (final e in (j['entries'] as List? ?? const []))
        if (e is Map) LeagueEntry.fromJson(e.cast<String, dynamic>()),
    ],
  );

  final List<LeagueEntry> entries;
  final int promotedPlaces;
  final int relegatedPlaces;

  int get size => entries.length;
  LeagueEntry? get me => entries.where((e) => e.isMe).firstOrNull;
}

/// A closed week the player has not collected yet.
final class LeagueResult {
  const LeagueResult({
    required this.weekStart,
    required this.rank,
    required this.groupSize,
    required this.sheets,
    required this.outcome,
    required this.tierAfter,
    this.prizeCoins = 0,
    this.earlierCoins = 0,
  });

  factory LeagueResult.fromJson(Map<String, dynamic> j) => LeagueResult(
    weekStart: j['week_start'] as String? ?? '',
    rank: _int(j['rank'], 1),
    groupSize: _int(j['group_size'], 1),
    sheets: _int(j['levels_cleared']),
    outcome: LeagueOutcome.fromWire(j['outcome']),
    tierAfter: LeagueTier.of(_int(j['tier_after'], 1)),
    prizeCoins: _int(j['prize_coins']),
    earlierCoins: _int(j['earlier_coins']),
  );

  /// The Monday of that week (yyyy-MM-dd); names it when collecting.
  final String weekStart;
  final int rank;
  final int groupSize;
  final int sheets;
  final LeagueOutcome outcome;
  final LeagueTier tierAfter;
  final int prizeCoins;

  /// Prizes of older uncollected weeks, paid by the same collect.
  final int earlierCoins;

  int get totalCoins => prizeCoins + earlierCoins;
}

final class League {
  const League({required this.status, required this.tier, required this.timeLeft, this.group, this.result});

  factory League.fromJson(Map<String, dynamic> j) {
    DateTime? time(Object? v) => v is String ? DateTime.tryParse(v) : null;
    // Measured on the server's clock: a wrong device clock changes nothing.
    final ends = time(j['ends_at']);
    final now = time(j['server_time']);
    final left = ends == null || now == null ? Duration.zero : ends.difference(now);
    final group = j['group'];
    final result = j['result'];
    return League(
      status: switch (j['status']) {
        'active' when group is Map => LeagueStatus.active,
        'settling' => LeagueStatus.settling,
        _ => LeagueStatus.notJoined,
      },
      tier: LeagueTier.of(_int(j['tier'], 1)),
      timeLeft: left.isNegative ? Duration.zero : left,
      group: group is Map ? LeagueGroup.fromJson(group.cast<String, dynamic>()) : null,
      result: result is Map ? LeagueResult.fromJson(result.cast<String, dynamic>()) : null,
    );
  }

  final LeagueStatus status;
  final LeagueTier tier;

  /// Until the week ends, when this was loaded.
  final Duration timeLeft;
  final LeagueGroup? group;
  final LeagueResult? result;
}

enum LeagueAccess {
  /// [LeagueFetch.league] is there.
  ready,

  /// The server has leagues, this player has no session.
  signedOut,

  /// Could not be reached right now.
  offline,

  /// The server has no leagues (an older API): show nothing at all.
  unsupported,
}

final class LeagueFetch {
  const LeagueFetch(this.access, [this.league]);

  final LeagueAccess access;
  final League? league;
}

/// Weekly leagues. The server places players, counts scores and decides
/// prizes; the app only shows them and collects.
abstract interface class LeaguePort {
  Future<LeagueFetch> fetch();

  /// Collects [result] and credits its coins locally. The coins paid (0 is
  /// fine: a week without a prize, or already collected on another device),
  /// or null when the server could not be reached.
  Future<int?> collect(LeagueResult result);
}

class LeagueService implements LeaguePort {
  LeagueService(this._api, this._db, {this._pushFirst});

  final ApiService _api;
  final AppDatabase _db;

  /// Sends pending clears, so a sheet cleared seconds ago already counts.
  final Future<void> Function()? _pushFirst;
  static const _pushLimit = Duration(seconds: 4);

  @override
  Future<LeagueFetch> fetch() async {
    final session = _api.isAuthenticated;
    if (session) {
      try {
        await _pushFirst?.call().timeout(_pushLimit);
      } on Object catch (e) {
        AppLog.warn('League: pending clears not sent first: $e');
      }
    }
    // Without a session this only asks whether the server has leagues.
    final r = await _api.league(authenticated: session);
    final data = r.value;
    if (r.isSuccess && data != null) {
      // Anything but a league object (a proxy page, a future shape).
      if (data['status'] is! String) return const LeagueFetch(LeagueAccess.unsupported);
      try {
        return LeagueFetch(LeagueAccess.ready, League.fromJson(data));
      } on Object catch (e) {
        AppLog.warn('League: unreadable response: $e');
        return const LeagueFetch(LeagueAccess.unsupported);
      }
    }
    return LeagueFetch(switch (r.failure) {
      ApiFailure.unauthorized => session ? LeagueAccess.offline : LeagueAccess.signedOut,
      ApiFailure.validation || ApiFailure.forbidden || ApiFailure.badResponse => LeagueAccess.unsupported,
      _ => LeagueAccess.offline,
    });
  }

  @override
  Future<int?> collect(LeagueResult result) async {
    final r = await _api.claimLeague(result.weekStart);
    final data = r.value;
    if (!r.isSuccess || data == null) return null;
    // Server grants, credited once by key: the next pull may list the same
    // ones, and covers a lost response.
    await CoinGrants(_db).credit(data['pending_coin_grants'] as List?);
    return _int(data['coins']);
  }
}
