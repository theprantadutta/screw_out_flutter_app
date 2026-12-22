import '../game/generator/daily.dart';
import 'progress_service.dart';

/// Covers one missed day so a daily streak carries on across it. The saved
/// day never adds to the streak. Offered only on the day after the miss, for
/// streaks worth keeping, and never twice in a row: the day before the missed
/// one must have been played.
abstract final class StreakSaver {
  static const price = 100;

  /// Shorter streaks are quicker to rebuild than to save.
  static const minStreak = 3;

  static const itemType = 'streak_saver';

  static int missedDayKey(DateTime today) => DailySheets.dateKey(DateTime(today.year, today.month, today.day - 1));

  /// The streak a saver would keep today; null when there is nothing to save.
  static int? offer(ProgressSnapshot p, DateTime today) {
    final missed = missedDayKey(today);
    if (p.dailyDone.contains(missed) || p.savedDays.contains(missed)) return null;
    final before = DateTime(today.year, today.month, today.day - 2);
    if (!p.dailyDone.contains(DailySheets.dateKey(before))) return null;
    final streak = dailyStreak(p.dailyDone, before, saved: p.savedDays);
    return streak >= minStreak ? streak : null;
  }

  /// Pro covers one saver per calendar month.
  static bool freeWithPro(ProgressSnapshot p, DateTime today) {
    final last = p.lastProSaver?.toLocal();
    return last == null || last.year != today.year || last.month != today.month;
  }
}
