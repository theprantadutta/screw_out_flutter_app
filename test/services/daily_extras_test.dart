import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/game/domain/level.dart';
import 'package:screw_out/game/generator/weekend.dart';
import 'package:screw_out/presentation/bloc/game/game_host.dart';
import 'package:screw_out/services/badges.dart';
import 'package:screw_out/services/cosmetics.dart';
import 'package:screw_out/services/daily_archive.dart';
import 'package:screw_out/services/progress_service.dart';
import 'package:screw_out/services/streak_saver.dart';
import 'package:screw_out/services/sync/pull_merger.dart';

LevelResult _win(int id, {bool daily = false, SpecialSheet? special}) => LevelResult(
  level: Level(
    id: id,
    code: 'X',
    chapter: 0,
    title: 'X',
    trayCapacity: 3,
    panels: const [Panel.rect(id: 'a', x: 20, y: 20, w: 100, h: 100, depth: 0, label: 'PL-01')],
    screws: const [Screw(id: 'a0', panelId: 'a', x: 70, y: 70)],
  ),
  moves: 1,
  elapsed: const Duration(seconds: 20),
  mastered: true,
  usedHint: false,
  restarted: false,
  rescued: false,
  isDaily: daily,
  special: special,
);

void main() {
  late AppDatabase db;
  late ProgressService progress;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
    progress = ProgressService(db);
  });
  tearDown(() => db.close());

  Future<void> play(Iterable<int> days) async {
    for (final d in days) {
      await progress.recordClear(_win(d, daily: true));
    }
  }

  group('streaks', () {
    test('a saved day keeps the streak without adding to it', () {
      expect(dailyStreak({20261001, 20261002, 20261004}, DateTime(2026, 10, 4)), 1);
      expect(dailyStreak({20261001, 20261002, 20261004}, DateTime(2026, 10, 4), saved: {20261003}), 3);
      expect(dailyStreak({20261001, 20261002}, DateTime(2026, 10, 4), saved: {20261003}), 2, reason: 'not played yet today');
      expect(dailyStreak({}, DateTime(2026, 10, 4), saved: {20261003}), 0);
      expect(bestStreak({20261001, 20261002, 20261004}, saved: {20261003}), 3);
      expect(previousStreakBefore({20261001, 20261002}, 20261004, saved: {20261003}), isNull);
    });

    test('steps by calendar day all year, clock changes included', () {
      final days = {for (var i = 0; i < 365; i++) DateTime(2026, 1, 1 + i)}.map((d) => d.year * 10000 + d.month * 100 + d.day).toSet();
      expect(dailyStreak(days, DateTime(2026, 12, 31)), 365);
    });
  });

  group('streak saver', () {
    final today = DateTime(2026, 10, 5, 9);

    test('offered only the day after one missed day, from three days up', () async {
      await play([20261001, 20261002, 20261003]);
      expect(StreakSaver.offer(await progress.snapshot(), today), 3);
      expect(StreakSaver.offer(await progress.snapshot(), DateTime(2026, 10, 4)), isNull, reason: 'nothing missed yet');
      expect(StreakSaver.offer(await progress.snapshot(), DateTime(2026, 10, 6)), isNull, reason: 'two days missed');
      await play([20261005]);
      expect(StreakSaver.offer(await progress.snapshot(), today), 3, reason: 'still possible after playing today');
    });

    test('short streaks are not offered', () async {
      await play([20261002, 20261003]);
      expect(StreakSaver.offer(await progress.snapshot(), today), isNull);
    });

    test('costs coins, syncs, and cannot be bought twice', () async {
      await play([20261001, 20261002, 20261003]);
      final before = (await progress.snapshot()).coins;
      expect(await progress.saveStreak(today, isPro: false), isTrue);
      final s = await progress.snapshot();
      expect(s.coins, before - StreakSaver.price);
      expect(s.savedDays, {20261004});
      expect(s.streakOn(today), 3);
      expect(await progress.saveStreak(today, isPro: false), isFalse);
      expect((await progress.snapshot()).coins, before - StreakSaver.price);
      final queued = await db.select(db.syncQueue).get();
      expect(queued.where((q) => q.entityKey == 'streak_saver:20261004'), hasLength(1));

      // Skipping again right after a saved day: nothing to offer.
      expect(StreakSaver.offer(s, DateTime(2026, 10, 6)), isNull);
    });

    test('too few coins changes nothing', () async {
      await play([20261001, 20261002, 20261003]);
      await progress.spend((await progress.snapshot()).coins, 'test');
      expect(await progress.saveStreak(today, isPro: false), isFalse);
      expect((await progress.snapshot()).savedDays, isEmpty);
    });

    test('Pro: one free a month, then coins', () async {
      final now = DateTime.now();
      int key(int ago) {
        final d = DateTime(now.year, now.month, now.day - ago);
        return d.year * 10000 + d.month * 100 + d.day;
      }

      await play([key(4), key(3), key(2)]);
      final before = (await progress.snapshot()).coins;
      expect(StreakSaver.freeWithPro(await progress.snapshot(), now), isTrue);
      expect(await progress.saveStreak(now, isPro: true), isTrue);
      final s = await progress.snapshot();
      expect(s.coins, before);
      expect(StreakSaver.freeWithPro(s, now), isFalse);
      expect(StreakSaver.freeWithPro(s, DateTime(now.year, now.month + 1)), isTrue);
    });

    test('restores on another device', () async {
      await PullMerger(db).apply({
        'unlocked_items': [
          {'item_type': 'streak_saver', 'item_id': '20261004', 'unlocked_by': 'pro', 'unlocked_at': '2026-10-05T08:00:00Z'},
          {'item_type': 'daily_archive', 'item_id': '20260901', 'unlocked_by': 'reward', 'unlocked_at': '2026-10-05T08:00:00Z'},
        ],
      });
      final s = await progress.snapshot();
      expect(s.savedDays, {20261004});
      expect(s.archiveDone, {20260901});
      expect(s.lastProSaver?.toUtc(), DateTime.utc(2026, 10, 5, 8));
      expect(s.unlocked, {'blueprint'}, reason: 'not a theme');
    });
  });

  group('archive', () {
    final today = DateTime(2026, 12, 22, 15);

    test('last seven days are free, the rest needs Pro, today is not in it', () {
      expect(DailyArchive.canPlay(DateTime(2026, 12, 21), today, isPro: false), isTrue);
      expect(DailyArchive.canPlay(DateTime(2026, 12, 15), today, isPro: false), isTrue);
      expect(DailyArchive.canPlay(DateTime(2026, 12, 14), today, isPro: false), isFalse);
      expect(DailyArchive.canPlay(DateTime(2026), today, isPro: true), isTrue);
      expect(DailyArchive.canPlay(DateTime(2025, 12, 31), today, isPro: true), isFalse);
      expect(DailyArchive.canPlay(DateTime(2026, 12, 22), today, isPro: true), isFalse);
      expect(DailyArchive.parseKey(20260231), isNull);
      expect(DailyArchive.parseKey(20260228), DateTime(2026, 2, 28));
    });

    test('a past sheet pays once and never touches the streak or the daily board', () async {
      final r = await progress.recordClear(_win(20261001, special: SpecialSheet.archive));
      expect(r.coins, Rewards.archive);
      expect((await progress.recordClear(_win(20261001, special: SpecialSheet.archive))).coins, 0);
      final s = await progress.snapshot();
      expect(s.archiveDone, {20261001});
      expect(s.dailyDone, isEmpty);
      expect(s.clears, isEmpty);
      expect((await db.select(db.syncQueue).get()).where((q) => q.dataType == SyncDataType.daily), isEmpty);
    });

    test('a day already played on its own day pays nothing again', () async {
      await play([20261001]);
      expect((await progress.recordClear(_win(20261001, special: SpecialSheet.archive))).coins, 0);
    });
  });

  group('weekend job', () {
    test('open Friday to Sunday', () {
      expect(WeekendSheets.fridayOf(DateTime(2026, 12, 17, 23, 59)), isNull);
      for (final d in [18, 19, 20]) {
        expect(WeekendSheets.fridayOf(DateTime(2026, 12, d, 23)), DateTime(2026, 12, 18));
      }
      expect(WeekendSheets.fridayOf(DateTime(2026, 12, 21)), isNull);
      expect(WeekendSheets.codeFor(DateTime(2026, 12, 18), 3), 'W51-3');
      expect(WeekendSheets.codeFor(DateTime(2027, 1, 1), 1), 'W53-1');
    });

    test('five sheets finish it once: bonus and themes at 1 and 4 weekends', () async {
      Future<LevelReward> weekend(DateTime friday) async {
        late LevelReward last;
        for (var n = 1; n <= WeekendSheets.count; n++) {
          last = await progress.recordClear(_win(WeekendSheets.idFor(friday, n), special: SpecialSheet.weekend));
        }
        return last;
      }

      final last = await weekend(DateTime(2026, 12, 4));
      expect(last.weekendFinished, isTrue);
      expect(last.coins, Rewards.weekendSheet + Rewards.weekendBonus);
      var s = await progress.snapshot();
      expect(s.coins, 5 * Rewards.weekendSheet + Rewards.weekendBonus);
      expect(s.unlocked, containsAll(['graphite']));
      expect(s.unlocked, isNot(contains('brass')));

      final again = await progress.recordClear(_win(WeekendSheets.idFor(DateTime(2026, 12, 4), 5), special: SpecialSheet.weekend));
      expect((again.coins, again.weekendFinished), (0, false));

      for (final d in [11, 18, 25]) {
        await weekend(DateTime(2026, 12, d));
      }
      s = await progress.snapshot();
      expect(s.weekendsFinished, 4);
      expect(s.unlocked, contains('brass'));
    });

    test('weekend themes are never part of a paid product', () {
      final weekend = {for (final t in Cosmetics.themes) if (t.weekends != null) t.id};
      expect(weekend, {'graphite', 'brass'});
      expect(Cosmetics.themesForProduct('themes_bundle').toSet().intersection(weekend), isEmpty);
    });
  });
}
