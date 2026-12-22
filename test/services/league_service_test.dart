import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:screw_out/core/network/api_service.dart';
import 'package:screw_out/core/network/connectivity_service.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/services/league_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _jwt() {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${b64({'alg': 'HS256'})}.${b64({'exp': 4102444800, 'sub': 'u1'})}.sig';
}

const _active = {
  'status': 'active',
  'week_start': '2026-10-12',
  'ends_at': '2026-10-19T00:00:00Z',
  'server_time': '2026-10-14T12:00:00Z',
  'tier': 2,
  'tier_key': 'draft',
  'tier_count': 5,
  'max_group_size': 20,
  'group': {
    'size': 2,
    'promoted_places': 1,
    'relegated_places': 0,
    'entries': [
      {'rank': 1, 'username': 'A', 'is_me': false, 'tier': 2, 'levels_cleared': 9, 'mastered_count': 4, 'outcome': 'promoted', 'prize_coins': 75},
      {'rank': 2, 'username': 'B', 'is_me': true, 'tier': 1, 'levels_cleared': 3, 'mastered_count': 1, 'outcome': 'stayed', 'prize_coins': 0},
    ],
  },
  'result': {
    'week_start': '2026-10-05', 'rank': 1, 'group_size': 6, 'levels_cleared': 12, 'outcome': 'promoted',
    'tier_before': 1, 'tier_after': 2, 'prize_coins': 100, 'earlier_coins': 50,
  },
};

const _claim = {
  'already_claimed': false,
  'coins': 100,
  'pending_coin_grants': [
    {
      'idempotency_key': 'league:2026-10-05:abc', 'amount': 100, 'type': 'grant', 'source': 'league',
      'description': 'Weekly league, place 1', 'created_at': '2026-10-12T08:00:00Z',
    },
  ],
};

void main() {
  late AppDatabase db;
  late List<http.Request> seen;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    seen = [];
    ApiService.baseUrlOverride = 'http://test/api/v1';
  });
  tearDown(() => db.close());

  Future<LeagueService> service(int status, Object body, {bool session = true, Future<void> Function()? pushFirst}) async {
    SharedPreferences.setMockInitialValues(session ? {'jwt_access_token': _jwt(), 'backend_user_id': 'u1'} : {});
    final api = ApiService(
      ConnectivityService(),
      client: MockClient((r) async {
        seen.add(r);
        return http.Response(jsonEncode(body), status);
      }),
    );
    await api.initialize();
    return LeagueService(api, db, pushFirst: pushFirst);
  }

  Future<int> coins() async => (await db.select(db.playerProfile).getSingle()).coins;

  test('reads the league, after sending pending clears', () async {
    final order = <String>[];
    final s = await service(200, _active, pushFirst: () async => order.add('push after ${seen.length} requests'));
    final f = await s.fetch();

    expect(order, ['push after 0 requests']);
    expect(seen.single.url.path, '/api/v1/league');
    expect(seen.single.headers['Authorization'], startsWith('Bearer '));
    expect(f.access, LeagueAccess.ready);
    final league = f.league!;
    expect((league.status, league.tier, league.timeLeft), (LeagueStatus.active, LeagueTier.draft, const Duration(days: 4, hours: 12)));
    expect((league.group!.size, league.group!.promotedPlaces, league.group!.me!.username), (2, 1, 'B'));
    expect(league.group!.entries.first.outcome, LeagueOutcome.promoted);
    expect((league.result!.tierAfter, league.result!.totalCoins), (LeagueTier.draft, 150));
  });

  test('not joined, settling, and values this version does not know', () async {
    League of(Map<String, dynamic> j) => League.fromJson(j);
    expect(of({'status': 'not_joined', 'tier': 1}).status, LeagueStatus.notJoined);
    expect(of({'status': 'settling', 'tier': 9}).tier, LeagueTier.masterPlan);
    final odd = of({'status': 'paused', 'server_time': '2026-10-20T00:00:00Z', 'ends_at': '2026-10-19T00:00:00Z'});
    expect((odd.status, odd.tier, odd.timeLeft, odd.result), (LeagueStatus.notJoined, LeagueTier.sketch, Duration.zero, null));
  });

  test('an older API, no session, and no connection are told apart', () async {
    expect((await (await service(404, {})).fetch()).access, LeagueAccess.unsupported);
    expect((await (await service(404, {}, session: false)).fetch()).access, LeagueAccess.unsupported);
    expect((await (await service(503, {})).fetch()).access, LeagueAccess.offline);
    expect((await (await service(200, {'ok': true})).fetch()).access, LeagueAccess.unsupported);

    seen.clear();
    expect((await (await service(401, {}, session: false)).fetch()).access, LeagueAccess.signedOut);
    expect(seen.single.headers.containsKey('Authorization'), isFalse);
  });

  test('a failing push does not hide the league', () async {
    final s = await service(200, _active, pushFirst: () async => throw StateError('down'));
    expect((await s.fetch()).access, LeagueAccess.ready);
  });

  test('collecting twice credits the coins once', () async {
    final s = await service(200, _claim);
    final result = League.fromJson(_active).result!;
    final before = await coins();

    expect(await s.collect(result), 100);
    expect(jsonDecode(seen.last.body), {'week_start': '2026-10-05'});
    expect(await coins(), before + 100);

    await s.collect(result);
    expect(await coins(), before + 100);
    final ledger = await db.select(db.coinTransactions).get();
    expect(ledger.where((t) => t.id == 'league:2026-10-05:abc'), hasLength(1));
  });

  test('a collect that does not reach the server credits nothing', () async {
    final s = await service(503, {});
    final before = await coins();
    expect(await s.collect(League.fromJson(_active).result!), isNull);
    expect(await coins(), before);
  });
}
