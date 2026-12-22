import '../domain/level.dart';
import 'curriculum.dart';
import 'daily.dart';
import 'generator.dart';

/// Bump only together with a migration note: it changes every future weekend.
const kWeekendGeneratorVersion = 1;

/// The weekend job: five bigger sheets, the same for everyone, open from
/// Friday to Sunday (the player's own calendar) and generated offline from
/// the Friday's date.
final class WeekendSheets {
  const WeekendSheets({this.generator = const LevelGenerator()});

  final LevelGenerator generator;

  static const count = 5;

  /// The Friday of the weekend [now] falls in; null from Monday to Thursday.
  static DateTime? fridayOf(DateTime now) =>
      now.weekday < DateTime.friday ? null : DateTime(now.year, now.month, now.day - (now.weekday - DateTime.friday));

  /// Sheet id: the Friday's yyyymmdd followed by the sheet number (1 to 5).
  static int idFor(DateTime friday, int number) => DailySheets.dateKey(friday) * 10 + number;

  /// The Friday's yyyymmdd inside a sheet id.
  static int weekendOf(int id) => id ~/ 10;

  /// `W51-3`: ISO week of the Friday, then the sheet number.
  static String codeFor(DateTime friday, int number) {
    final thursday = DateTime.utc(friday.year, friday.month, friday.day - 1);
    final week = thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
    return 'W${week.toString().padLeft(2, '0')}-$number';
  }

  /// Each sheet is a little bigger than the one before.
  static LevelSpec specFor(int number) => switch (number) {
    1 => _spec((3, 4), (5, 7), (10, 17), (0.1, 0.6), 3),
    2 => _spec((3, 5), (6, 8), (12, 20), (0.06, 0.5), 4),
    3 => _spec((4, 5), (7, 9), (12, 22), (0.04, 0.45), 5),
    4 => _spec((4, 5), (7, 10), (14, 24), (0.02, 0.4), 6),
    _ => _spec((4, 6), (9, 11), (16, 27), (0.01, 0.4), 6),
  };

  static LevelSpec _spec((int, int) layers, (int, int) panels, (int, int) screws, (double, double) band, int blocked) => LevelSpec(
    layers: layers,
    panels: panels,
    screwsPerPanel: (1, 3),
    totalScrews: screws,
    circleChance: 0.4,
    extraTray: 0,
    minTray: 3,
    maxTray: 5,
    randomWin: band,
    minBlocked: blocked,
  );

  Level sheetFor(DateTime friday, int number) {
    final id = idFor(friday, number);
    final title = kSheetTitles[(id * 37 + 11) % kDailyTitles];
    // The first seed nearly always works; the rest only guard the weekend
    // against ever missing a sheet (tested over years of weekends).
    for (var attempt = 0; attempt < 8; attempt++) {
      final seed = (id * 2246822519 + (kWeekendGeneratorVersion + attempt * 16) * 0x9E3779B1) & 0x7FFFFFFF;
      final result = generator.generate(
        seed: seed,
        spec: specFor(number),
        id: id,
        code: codeFor(friday, number),
        chapter: 0,
        title: title,
        mechanics: const ['weekend'],
      );
      if (result != null) return result.level;
    }
    throw StateError('Weekend generation failed for $id');
  }
}
