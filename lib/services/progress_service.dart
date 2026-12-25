import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/database/app_database.dart';
import '../game/engine/engine.dart';
import '../game/generator/curriculum.dart';
import '../game/generator/weekend.dart';
import '../presentation/bloc/game/game_host.dart';
import 'cosmetics.dart';
import 'daily_archive.dart';
import 'streak_saver.dart';
import 'welcome_gift.dart';

/// Coin rewards (light, never pressure - design system §9).
abstract final class Rewards {
  /// First clear of a campaign sheet: 15 + 5 × chapter (DWG 024 → +25).
  static int firstClear(int chapter) => 15 + 5 * chapter.clamp(1, 10);
  static const masteryBonus = 5;
  static const chapterBonus = 200;
  static const daily = 50;

  /// First clear of a past daily from the archive.
  static const archive = 10;

  /// Each weekend sheet, then the whole set of five.
  static const weekendSheet = 20;
  static const weekendBonus = 150;

  /// Bonus when today's daily extends a streak to a milestone: day 3, 7 and
  /// 14, then every further 7 days. 0 on any other day. Coins only.
  static int streakBonus(int streakDays) => switch (streakDays) {
    3 => 25,
    7 => 75,
    14 => 150,
    final d when d > 14 && d % 7 == 0 => 100,
    _ => 0,
  };
}

/// Everything the player has earned, as one immutable snapshot.
final class ProgressSnapshot {
  const ProgressSnapshot({
    required this.clears,
    required this.coins,
    required this.equippedTheme,
    required this.unlocked,
    required this.dailyDone,
    this.archiveDone = const {},
    this.savedDays = const {},
    this.lastProSaver,
    this.weekendDone = const {},
    this.welcomeGiftTaken = false,
  });

  static const empty = ProgressSnapshot(
    clears: {},
    coins: 0,
    equippedTheme: Cosmetics.defaultTheme,
    unlocked: {Cosmetics.defaultTheme},
    dailyDone: {},
  );

  final Map<int, LevelClear> clears;
  final int coins;
  final String equippedTheme;

  /// Owned theme ids.
  final Set<String> unlocked;

  /// Completed daily date keys (yyyymmdd).
  final Set<int> dailyDone;

  /// Past dailies finished from the archive (yyyymmdd). Never in a streak.
  final Set<int> archiveDone;

  /// Missed days covered by a streak saver (yyyymmdd).
  final Set<int> savedDays;

  /// When Pro's free monthly streak saver was last used.
  final DateTime? lastProSaver;

  /// Finished weekend sheets (WeekendSheets ids).
  final Set<int> weekendDone;

  /// The first-week gift was collected (WelcomeGift).
  final bool welcomeGiftTaken;

  /// The daily streak as of [today], across saved days.
  int streakOn(DateTime today) => dailyStreak(dailyDone, today, saved: savedDays);

  /// Sheets finished in the weekend starting on Friday [weekend] (yyyymmdd).
  int weekendProgress(int weekend) => weekendDone.where((id) => WeekendSheets.weekendOf(id) == weekend).length;

  /// Weekends with every sheet finished.
  int get weekendsFinished =>
      {for (final id in weekendDone) WeekendSheets.weekendOf(id)}.where((w) => weekendProgress(w) >= WeekendSheets.count).length;

  bool isCleared(int id) => clears.containsKey(id);
  bool isMastered(int id) => clears[id]?.mastered ?? false;

  /// Highest unlocked sheet: first uncleared one after the furthest clear
  /// contiguous from 1. Sheets unlock strictly in order.
  int get currentLevel {
    var id = 1;
    while (clears.containsKey(id)) {
      id++;
    }
    return id;
  }

  bool isUnlocked(int id) => id <= currentLevel;

  int clearedIn(int chapter) => _countIn(chapter, (c) => true);
  int masteredIn(int chapter) => _countIn(chapter, (c) => c.mastered);

  int _countIn(int chapter, bool Function(LevelClear) test) {
    final first = (chapter - 1) * kLevelsPerChapter + 1;
    var n = 0;
    for (var id = first; id < first + kLevelsPerChapter; id++) {
      final c = clears[id];
      if (c != null && test(c)) n++;
    }
    return n;
  }

  int get totalCleared => clears.length;
  int get totalMastered => clears.values.where((c) => c.mastered).length;
}

/// Daily streak: consecutive completed days ending today (or yesterday, so a
/// streak isn't "lost" before the player has had a chance today). A day in
/// [saved] keeps the streak going without adding to it.
int dailyStreak(Set<int> done, DateTime today, {Set<int> saved = const {}}) {
  int key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
  // Calendar steps, not 24 hours: a day with a clock change is shorter or longer.
  DateTime before(DateTime d) => DateTime(d.year, d.month, d.day - 1);
  var day = DateTime(today.year, today.month, today.day);
  if (!done.contains(key(day))) day = before(day);
  var streak = 0;
  while (true) {
    if (done.contains(key(day))) {
      streak++;
    } else if (!saved.contains(key(day))) {
      return streak;
    }
    day = before(day);
  }
}

/// When the daily on [dateKey] (yyyymmdd) starts a new streak after a gap,
/// the length of the streak that ended (the run up to the last daily done
/// before it); null when the streak continued or there was none before.
int? previousStreakBefore(Set<int> done, int dateKey, {Set<int> saved = const {}}) {
  final yesterday = DateTime(dateKey ~/ 10000, dateKey ~/ 100 % 100, dateKey % 100 - 1);
  int key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
  if (done.contains(key(yesterday)) || saved.contains(key(yesterday))) return null;
  final earlier = done.where((k) => k < dateKey);
  if (earlier.isEmpty) return null;
  final last = earlier.reduce((a, b) => a > b ? a : b);
  return dailyStreak(earlier.toSet(), DateTime(last ~/ 10000, last ~/ 100 % 100, last % 100), saved: saved);
}

/// Local progress, wallet and cosmetics. Writes go to Drift first and are
/// enqueued for sync in the same transaction.
class ProgressService {
  ProgressService(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  /// Synced unlocked-item type of a finished weekend sheet.
  static const weekendItemType = 'weekend_sheet';

  Stream<ProgressSnapshot> watch() {
    final clears = _db.select(_db.levelClears).watch();
    return clears.asyncMap((_) => snapshot());
  }

  /// Re-emits on any table the snapshot reads.
  Stream<ProgressSnapshot> watchAll() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {_db.levelClears, _db.playerProfile, _db.unlockedItems, _db.dailyCompletions},
      )
      .watch()
      .asyncMap((_) => snapshot());

  /// Moves and time of the daily sheet finished on [dateKey] (yyyymmdd), or
  /// null when that day was not played.
  Future<({int moves, Duration time})?> dailyResult(int dateKey) async {
    final row = await (_db.select(_db.dailyCompletions)..where((d) => d.dateKey.equals(dateKey))).getSingleOrNull();
    return row == null ? null : (moves: row.moves, time: Duration(milliseconds: row.timeMs));
  }

  Future<ProgressSnapshot> snapshot() async {
    final clears = await _db.select(_db.levelClears).get();
    final profile = await (_db.select(_db.playerProfile)..where((p) => p.id.equals(1))).getSingleOrNull();
    final items = await _db.select(_db.unlockedItems).get();
    Set<int> ids(String type) => {for (final i in items) if (i.itemType == type) ?int.tryParse(i.itemId)};
    final proSavers = [for (final i in items) if (i.itemType == StreakSaver.itemType && i.source == 'pro') i.unlockedAt]..sort();
    final daily = await _db.select(_db.dailyCompletions).get();
    return ProgressSnapshot(
      clears: {for (final c in clears) c.levelId: c},
      coins: profile?.coins ?? 0,
      equippedTheme: profile?.equippedTheme ?? Cosmetics.defaultTheme,
      unlocked: {Cosmetics.defaultTheme, for (final i in items) if (i.itemType == 'theme') i.itemId},
      dailyDone: {for (final d in daily) d.dateKey},
      archiveDone: ids(DailyArchive.itemType),
      savedDays: ids(StreakSaver.itemType),
      lastProSaver: proSavers.lastOrNull,
      weekendDone: ids(weekendItemType),
      welcomeGiftTaken: items.any((i) => i.itemType == WelcomeGift.itemType),
    );
  }

  // ---------------------------------------------------------------- clears

  /// Records a clear and pays rewards, atomically. Called once per win.
  Future<LevelReward> recordClear(LevelResult r) => _db.transaction(() async {
    final now = DateTime.now().toUtc();
    final before = await _coins();
    var earned = 0;
    var firstClear = false;
    var newBest = false;
    int? chapterCompleted;
    var streakDays = 0;
    var streakBonus = 0;

    if (r.special case final special?) return _recordSpecial(r, special, now, before);
    if (r.isDaily) {
      final key = r.level.id;
      final existing = await (_db.select(_db.dailyCompletions)..where((d) => d.dateKey.equals(key))).getSingleOrNull();
      if (existing == null) {
        firstClear = true;
        earned += Rewards.daily;
        await _db.into(_db.dailyCompletions).insert(
          DailyCompletionsCompanion.insert(
            dateKey: Value(key),
            moves: r.moves,
            timeMs: r.elapsed.inMilliseconds,
            completedAt: now,
          ),
        );
        await _db.enqueueSyncOutbox(
          dataType: SyncDataType.daily,
          entityKey: '$key',
          payload: {'date': _dateString(key), 'moves': r.moves, 'time_ms': r.elapsed.inMilliseconds, 'completed_at': now.toIso8601String()},
        );
        // Streak milestone: counted up to this daily's own date. Paid here
        // only (the first clear of that date on this device); a daily pulled
        // from another device is merged without rewards, so it never pays
        // twice.
        final days = {for (final d in await _db.select(_db.dailyCompletions).get()) d.dateKey};
        final saved = (await snapshot()).savedDays;
        streakDays = dailyStreak(days, DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100), saved: saved);
        streakBonus = Rewards.streakBonus(streakDays);
      }
    } else {
      final existing = await (_db.select(_db.levelClears)..where((c) => c.levelId.equals(r.level.id))).getSingleOrNull();
      if (existing == null) {
        firstClear = true;
        earned += Rewards.firstClear(r.level.chapter);
        if (r.mastered) earned += Rewards.masteryBonus;
        await _db.into(_db.levelClears).insert(
          LevelClearsCompanion.insert(
            levelId: Value(r.level.id),
            bestMoves: r.moves,
            bestTimeMs: r.elapsed.inMilliseconds,
            mastered: Value(r.mastered),
            firstClearedAt: now,
            lastClearedAt: now,
          ),
        );
      } else {
        if (r.mastered && !existing.mastered) earned += Rewards.masteryBonus;
        newBest = r.moves < existing.bestMoves || (r.mastered && !existing.mastered);
        await (_db.update(_db.levelClears)..where((c) => c.levelId.equals(r.level.id))).write(
          LevelClearsCompanion(
            bestMoves: Value(r.moves < existing.bestMoves ? r.moves : existing.bestMoves),
            bestTimeMs: Value(r.elapsed.inMilliseconds < existing.bestTimeMs ? r.elapsed.inMilliseconds : existing.bestTimeMs),
            mastered: Value(existing.mastered || r.mastered),
            clears: Value(existing.clears + 1),
            lastClearedAt: Value(now),
          ),
        );
      }
      await _db.enqueueSyncOutbox(dataType: SyncDataType.progress, entityKey: '${r.level.id}');

      // Chapter complete (first time only).
      if (firstClear) {
        final chapter = r.level.chapter;
        final first = (chapter - 1) * kLevelsPerChapter + 1;
        final cleared = await (_db.select(_db.levelClears)
              ..where((c) => c.levelId.isBetweenValues(first, first + kLevelsPerChapter - 1)))
            .get();
        if (cleared.length == kLevelsPerChapter) {
          chapterCompleted = chapter;
          earned += Rewards.chapterBonus;
          final theme = Cosmetics.chapterReward(chapter);
          if (theme != null) await _unlock(theme, 'chapter', now);
        }
      }
    }

    if (earned > 0) await _earn(earned, r.isDaily ? 'daily' : 'level_clear', r.level.id, now);
    if (streakBonus > 0) await _earn(streakBonus, 'streak_bonus', r.level.id, now);
    return LevelReward(
      coins: earned + streakBonus,
      balanceBefore: before,
      balanceAfter: before + earned + streakBonus,
      firstClear: firstClear,
      chapterCompleted: chapterCompleted,
      newBest: newBest,
      streakDays: streakDays,
      streakBonus: streakBonus,
    );
  });

  /// A past daily or a weekend sheet: pays once, and stays out of campaign
  /// progress, streaks and boards.
  Future<LevelReward> _recordSpecial(LevelResult r, SpecialSheet special, DateTime now, int before) async {
    final id = r.level.id;
    final snap = await snapshot();
    var coins = 0;
    var weekendFinished = false;
    final first = switch (special) {
      SpecialSheet.archive => !snap.archiveDone.contains(id) && !snap.dailyDone.contains(id),
      SpecialSheet.weekend => !snap.weekendDone.contains(id),
    };
    if (first) {
      switch (special) {
        case SpecialSheet.archive:
          await _addItem(DailyArchive.itemType, '$id', 'reward', now);
          coins = Rewards.archive;
          await _earn(coins, 'daily_archive', id, now);
        case SpecialSheet.weekend:
          await _addItem(weekendItemType, '$id', 'reward', now);
          coins = Rewards.weekendSheet;
          await _earn(coins, 'weekend_sheet', id, now);
          final after = await snapshot();
          if (after.weekendProgress(WeekendSheets.weekendOf(id)) == WeekendSheets.count) {
            weekendFinished = true;
            coins += Rewards.weekendBonus;
            await _earn(Rewards.weekendBonus, 'weekend_bonus', id, now);
            for (final t in Cosmetics.themes) {
              if (t.weekends != null && after.weekendsFinished >= t.weekends! && !after.unlocked.contains(t.id)) {
                await _unlock(t.id, 'weekend', now);
              }
            }
          }
      }
    }
    return LevelReward(
      coins: coins,
      balanceBefore: before,
      balanceAfter: before + coins,
      firstClear: first,
      weekendFinished: weekendFinished,
    );
  }

  /// Covers yesterday with a streak saver: free once a month with Pro, else
  /// coins. False (nothing changes) when there is nothing to save or the
  /// balance is too low.
  Future<bool> saveStreak(DateTime today, {required bool isPro}) => _db.transaction(() async {
    final snap = await snapshot();
    if (StreakSaver.offer(snap, today) == null) return false;
    final free = isPro && StreakSaver.freeWithPro(snap, today);
    if (!free && snap.coins < StreakSaver.price) return false;
    final now = DateTime.now().toUtc();
    if (!free) await _ledger(-StreakSaver.price, 'streak_saver', null, now);
    await _addItem(StreakSaver.itemType, '${StreakSaver.missedDayKey(today)}', free ? 'pro' : 'coins', now);
    return true;
  });

  /// Collects the first-week gift. False (nothing changes) when it is not
  /// waiting, so a double tap pays once.
  Future<bool> claimWelcomeGift(DateTime today) => _db.transaction(() async {
    if (!WelcomeGift.readyAt(await snapshot(), today)) return false;
    final now = DateTime.now().toUtc();
    await _ledger(WelcomeGift.coins, WelcomeGift.reason, null, now);
    await _addItem(WelcomeGift.itemType, WelcomeGift.itemId, 'reward', now);
    return true;
  });

  // --------------------------------------------------------------- wallet

  Future<int> _coins() async =>
      (await (_db.select(_db.playerProfile)..where((p) => p.id.equals(1))).getSingleOrNull())?.coins ?? 0;

  Future<void> earn(int amount, String reason) =>
      _db.transaction(() => _earn(amount, reason, null, DateTime.now().toUtc()));

  Future<void> _earn(int amount, String reason, int? levelId, DateTime now) async {
    await _ledger(amount, reason, levelId, now);
  }

  /// Spends coins; false (no change) when the balance is too low.
  Future<bool> spend(int amount, String reason) => _db.transaction(() async {
    if (await _coins() < amount) return false;
    await _ledger(-amount, reason, null, DateTime.now().toUtc());
    return true;
  });

  Future<void> _ledger(int amount, String reason, int? levelId, DateTime now) async {
    final id = _uuid.v4();
    await _db.into(_db.coinTransactions).insert(
      CoinTransactionsCompanion.insert(id: id, amount: amount, reason: reason, levelId: Value(levelId), createdAt: now),
    );
    await _db.customUpdate(
      'UPDATE player_profile SET coins = coins + ?, updated_at = ?, coins_updated_at = ? WHERE id = 1',
      variables: [Variable.withInt(amount), Variable.withDateTime(now), Variable.withDateTime(now)],
      updates: {_db.playerProfile},
    );
    await _db.enqueueSyncOutbox(
      dataType: SyncDataType.coinTransaction,
      entityKey: id,
      payload: {
        'id': id,
        'amount': amount,
        'reason': reason,
        'level_id': levelId,
        'created_at': now.toIso8601String(),
      },
    );
    await _db.enqueueSyncOutbox(dataType: SyncDataType.coinBalance, entityKey: 'balance');
  }

  // ------------------------------------------------------------ cosmetics

  Future<void> _unlock(String themeId, String source, DateTime now) => _addItem('theme', themeId, source, now);

  /// Adds one owned item (theme, archive clear, saved day...) and syncs it.
  Future<void> _addItem(String type, String id, String source, DateTime now) async {
    await _db.into(_db.unlockedItems).insert(
      UnlockedItemsCompanion.insert(itemType: type, itemId: id, source: source, unlockedAt: now),
      mode: InsertMode.insertOrIgnore,
    );
    await _db.enqueueSyncOutbox(
      dataType: SyncDataType.unlockedItem,
      entityKey: '$type:$id',
      payload: {'item_type': type, 'item_id': id, 'source': source, 'unlocked_at': now.toIso8601String()},
    );
  }

  /// Grants themes from a store purchase / Pro (no coins involved).
  Future<void> grantThemes(Iterable<String> themeIds, String source) =>
      _db.transaction(() async {
        final now = DateTime.now().toUtc();
        for (final t in themeIds) {
          await _unlock(t, source, now);
        }
      });

  /// Buys a theme with coins. False when unaffordable or already owned.
  Future<bool> buyTheme(String themeId) => _db.transaction(() async {
    final theme = Cosmetics.byId(themeId);
    if (theme == null || theme.price == null) return false;
    final owned = await (_db.select(_db.unlockedItems)
          ..where((i) => i.itemType.equals('theme') & i.itemId.equals(themeId)))
        .getSingleOrNull();
    if (owned != null) return false;
    if (await _coins() < theme.price!) return false;
    final now = DateTime.now().toUtc();
    await _ledger(-theme.price!, 'theme:$themeId', null, now);
    await _unlock(themeId, 'coins', now);
    return true;
  });

  Future<void> equipTheme(String themeId) => _db.transaction(() async {
    await (_db.update(_db.playerProfile)..where((p) => p.id.equals(1))).write(
      PlayerProfileCompanion(equippedTheme: Value(themeId), updatedAt: Value(DateTime.now().toUtc())),
    );
    await _db.enqueueSyncOutbox(dataType: SyncDataType.equipped, entityKey: 'theme');
  });

  // ---------------------------------------------------------- saved games

  Future<SavedGame?> savedGame(int levelId) async {
    final row = await (_db.select(_db.savedGames)..where((s) => s.levelId.equals(levelId))).getSingleOrNull();
    if (row == null) return null;
    try {
      return SavedGame.fromJson((jsonDecode(row.json) as Map).cast());
    } on Object {
      return null; // corrupt/old format: start fresh
    }
  }

  Future<void> saveGame(SavedGame game) => _db.into(_db.savedGames).insertOnConflictUpdate(
    SavedGamesCompanion.insert(
      levelId: Value(game.levelId),
      json: jsonEncode(game.toJson()),
      updatedAt: DateTime.now().toUtc(),
    ),
  );

  Future<void> clearGame(int levelId) =>
      (_db.delete(_db.savedGames)..where((s) => s.levelId.equals(levelId))).go();

  /// QA only: marks sheets 1…[upTo] cleared (not mastered), without
  /// rewards or sync. Debug builds only (see DebugScreen).
  Future<void> debugMarkCleared(int upTo) => _db.transaction(() async {
    final now = DateTime.now().toUtc();
    for (var id = 1; id <= upTo; id++) {
      await _db.into(_db.levelClears).insert(
        LevelClearsCompanion.insert(
          levelId: Value(id),
          bestMoves: 10,
          bestTimeMs: 30000,
          mastered: Value(id.isOdd),
          firstClearedAt: now,
          lastClearedAt: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  });

  /// QA only: wipes clears, coins, dailies, saved games and owned themes.
  Future<void> debugReset() => _db.transaction(() async {
    await _db.delete(_db.levelClears).go();
    await _db.delete(_db.dailyCompletions).go();
    await _db.delete(_db.savedGames).go();
    await (_db.delete(_db.unlockedItems)..where((i) => i.itemId.equals(Cosmetics.defaultTheme).not())).go();
    await _db.customUpdate(
      "UPDATE player_profile SET coins = 0, equipped_theme = 'blueprint' WHERE id = 1",
      updates: {_db.playerProfile},
    );
  });

  static String _dateString(int key) =>
      '${key ~/ 10000}-${((key ~/ 100) % 100).toString().padLeft(2, '0')}-${(key % 100).toString().padLeft(2, '0')}';
}
