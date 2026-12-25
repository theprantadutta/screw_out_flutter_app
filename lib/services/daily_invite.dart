import 'package:shared_preferences/shared_preferences.dart';

import '../game/generator/daily.dart';
import '../presentation/bloc/game/game_host.dart';
import 'app_log.dart';
import 'progress_service.dart';

/// Decides when the result card may point at today's daily sheet: a quiet
/// row on a card the player is already looking at, at most once a day.
abstract final class DailyInvite {
  /// Most new players leave before sheet 10, so waiting that long hid the
  /// daily from them. Not earlier than this: tapping at random clears about
  /// 1 daily in 12, but 2 of 3 of the sheets up to here.
  static const minClears = 8;

  static const _shownKey = 'daily_invite_shown_day';
  static const _openedKey = 'daily_opened';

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

  /// Whether the player has ever looked at the daily sheet.
  static Future<bool> everOpened() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_openedKey) == true;
    } on Object catch (e) {
      AppLog.warn('Daily opened check failed: $e');
      return false;
    }
  }

  static Future<void> markOpened() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_openedKey) != true) await prefs.setBool(_openedKey, true);
    } on Object catch (e) {
      AppLog.warn('Daily opened mark failed: $e');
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
