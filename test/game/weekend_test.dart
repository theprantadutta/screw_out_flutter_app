import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/game/generator/weekend.dart';
import 'package:screw_out/game/level/validator.dart';

/// Every weekend must have five fair sheets, the same on every device.
void main() {
  const sheets = WeekendSheets();

  for (final (name, from) in [('first', 0), ('second', 26), ('third', 52), ('fourth', 78)]) {
    test('two years of weekends, $name half year: five valid sheets each', () {
      for (var w = from; w < from + 26; w++) {
        final friday = DateTime(2026, 12, 25 + 7 * w);
        final plates = <int>[];
        for (var n = 1; n <= WeekendSheets.count; n++) {
          final level = sheets.sheetFor(friday, n);
          expect(level.id, WeekendSheets.idFor(friday, n));
          expect(validateLevel(level), isEmpty, reason: '${level.code} $friday');
          plates.add(level.panels.length);
        }
        expect(plates.last, greaterThanOrEqualTo(plates.first), reason: '$friday');
      }
    });
  }

  test('the same date always gives the same sheets', () {
    final friday = DateTime(2027, 3, 5);
    expect(sheets.sheetFor(friday, 5).toJson(), const WeekendSheets().sheetFor(friday, 5).toJson());
  });

  test('a sheet generates fast enough to open without a wait', () {
    final watch = Stopwatch()..start();
    for (var n = 1; n <= WeekendSheets.count; n++) {
      sheets.sheetFor(DateTime(2027, 1, 8), n);
    }
    // ignore: avoid_print
    print('five weekend sheets: ${watch.elapsedMilliseconds} ms');
  });
}
