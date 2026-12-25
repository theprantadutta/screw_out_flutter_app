/// When the local reminders fire. Pure, so the rules are unit-tested.
///
/// * The **daily** reminder: 19:00 local for today's sheet (tomorrow when
///   today's is done or 19:00 has passed). Held back in the first week until
///   the player has opened a daily: it used to arrive hours after the
///   install, about something they had never seen.
/// * The **comeback** reminder for new players: about a day after they last
///   played, during the install's first week. A local nudge reaches guests
///   who have no backend identity, and lands while the game is still fresh.
///   It is pushed back every time the app runs, so someone who keeps
///   playing never gets it.
///
/// At most one reminder per local calendar day: when the comeback would
/// share a day with the daily reminder, the daily one covers it.
abstract final class ReminderPlan {
  static const dailyHour = 19;
  static const comebackAfter = Duration(hours: 24);
  static const comebackWindow = Duration(days: 7);

  static DateTime dailyAt({required DateTime now, required bool todayDone}) {
    var fire = DateTime(now.year, now.month, now.day, dailyHour);
    if (todayDone || !fire.isAfter(now)) fire = DateTime(now.year, now.month, now.day + 1, dailyHour);
    return fire;
  }

  static bool _firstWeek(DateTime now, DateTime? installedAt) =>
      installedAt != null && now.difference(installedAt) < comebackWindow;

  /// Whether the daily reminder waits (see above).
  static bool holdDaily({required DateTime now, required DateTime? installedAt, required bool dailyOpened}) =>
      !dailyOpened && _firstWeek(now, installedAt);

  /// Null = no comeback reminder this time. [dailyAt]: when the daily
  /// reminder fires, null while it is held back.
  static DateTime? comebackAt({
    required DateTime now,
    required DateTime? installedAt,
    required bool enabled,
    required bool permitted,
    required DateTime? dailyAt,
  }) {
    if (!enabled || !permitted || !_firstWeek(now, installedAt)) return null;
    final fire = now.add(comebackAfter);
    if (dailyAt != null && _sameDay(fire, dailyAt)) return null;
    return fire;
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal();
    final y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }
}
