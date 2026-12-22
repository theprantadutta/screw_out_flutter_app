import '../game/generator/daily.dart';

/// Past daily sheets. The last [freeDays] are open to everyone, the rest come
/// with Pro. They pay a small first-clear reward and never touch the streak
/// or the daily board.
abstract final class DailyArchive {
  static const itemType = 'daily_archive';
  static const freeDays = 7;

  /// The first sheet in the archive.
  static final first = DateTime(2026);

  static DateTime? parseKey(int? key) {
    if (key == null) return null;
    final d = DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100);
    return DailySheets.dateKey(d) == key ? d : null;
  }

  /// [day] is a past sheet the archive holds.
  static bool contains(DateTime day, DateTime today) =>
      !day.isBefore(first) && day.isBefore(DateTime(today.year, today.month, today.day));

  static bool isFree(DateTime day, DateTime today) =>
      contains(day, today) && !day.isBefore(DateTime(today.year, today.month, today.day - freeDays));

  static bool canPlay(DateTime day, DateTime today, {required bool isPro}) =>
      contains(day, today) && (isPro || isFree(day, today));
}
