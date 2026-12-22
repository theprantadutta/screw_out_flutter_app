import 'package:shared_preferences/shared_preferences.dart';

import '../game/generator/daily.dart';
import '../presentation/bloc/game/game_host.dart';
import 'app_log.dart';
import 'progress_service.dart';

/// Decides when the result card may point at today's daily sheet: a quiet
/// row on a card the player is already looking at, at most once a day.
abstract final class DailyInvite {
  /// Sheet 10 ("Checkpoint") is the first natural milestone. Earlier the
  /// player is still learning and the daily would be too hard.
  static const minClears = 10;

  static const _shownKey = 'daily_invite_shown_day';

  /// Only after a *new* campaign sheet, from [minClears] sheets on, while
  /// today's daily is open. A finished chapter has its own ceremony.
  /// [progress] may or may not include the clear just made.
  static bool eligible({
    required LevelResult result,
    required LevelReward reward,
    required ProgressSnapshot progress,
    required DateTime today,
  }) =>
      !result.isDaily &&
      reward.firstClear &&
      reward.chapterCompleted == null &&
      {...progress.clears.keys, result.level.id}.length >= minClears &&
      !progress.dailyDone.contains(DailySheets.dateKey(today));

  /// Whether today's invite is still unused.
  static Future<bool> availableOn(DateTime today) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_shownKey) != DailySheets.dateKey(today);
    } on Object catch (e) {
      AppLog.warn('Daily invite check failed: $e');
      return false; // never risk a second one
    }
  }

  static Future<void> markShown(DateTime today) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_shownKey, DailySheets.dateKey(today));
    } on Object catch (e) {
      AppLog.warn('Daily invite mark failed: $e');
    }
  }
}
