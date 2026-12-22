import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/game/domain/board.dart';
import 'package:screw_out/game/domain/level.dart';
import 'package:screw_out/game/domain/move_result.dart';
import 'package:screw_out/game/engine/engine.dart';
import 'package:screw_out/game/engine/solver.dart';
import 'package:screw_out/game/generator/curriculum.dart';
import 'package:screw_out/game/generator/daily.dart';
import 'package:screw_out/game/generator/generator.dart';
import 'package:screw_out/game/generator/rng.dart';
import 'package:screw_out/game/level/level_pack.dart';
import 'package:screw_out/game/level/validator.dart';

void main() {
  test('rng is stable (pinned sequence)', () {
    final rng = SeededRng(20261015);
    // Pinned values: if these change, every daily sheet changes.
    final seq = [for (var i = 0; i < 4; i++) rng.nextUint32()];
    expect(seq, [1723338109, 2185057250, 2352635611, 2168576706]);
  });

  test('generator is deterministic', () {
    final plan = planFor(37);
    String gen() => jsonEncode(
      const LevelGenerator()
          .generate(
            seed: seedFor(37),
            spec: plan.spec,
            id: 37,
            code: codeFor(37),
            chapter: 2,
            title: titleFor(37),
          )!
          .level
          .toJson(),
    );
    expect(gen(), gen());
  });

  test('daily sheets: same date → same sheet; a year of dates all valid', () {
    const daily = DailySheets();
    final a = jsonEncode(daily.sheetFor(DateTime(2026, 10, 15)).toJson());
    final b = jsonEncode(daily.sheetFor(DateTime(2026, 10, 15, 23, 59)).toJson());
    expect(a, b);
    expect(DailySheets.codeFor(DateTime(2026, 10, 15)), 'D-288');
    final start = DateTime(2026, 1, 1);
    for (var d = 0; d < 366; d++) {
      final level = daily.sheetFor(start.add(Duration(days: d)));
      expect(validateLevel(level), isEmpty, reason: level.code);
    }
  });

  test('bundled packs: 160 contiguous, valid sheets', () {
    var expected = 1;
    for (var c = 1; c <= kBundledChapters; c++) {
      final pack = LevelPack.fromJson(
        (jsonDecode(
          File('assets/levels/ch${c.toString().padLeft(2, '0')}.json')
              .readAsStringSync(),
        ) as Map).cast(),
      );
      expect(pack.levels, hasLength(kLevelsPerChapter));
      for (final level in pack.levels) {
        expect(level.id, expected++);
        expect(level.chapter, c);
        expect(validateLevel(level), isEmpty, reason: level.code);
        expect(level.title, titleFor(level.id));
      }
    }
    expect(expected - 1, 160);
  });

  test('sheet titles: one per bundled sheet, never repeated', () {
    expect(kSheetTitles, hasLength(kBundledChapters * kLevelsPerChapter));
    expect(kSheetTitles.toSet(), hasLength(kSheetTitles.length));
  });

  test('daily titles are pinned: more campaign sheets never rename a daily', () {
    // Recorded with the 100-title list the daily shipped with.
    expect(kDailyTitles, 100);
    expect(DailySheets.titleFor(DateTime(2026, 10, 15)), 'Saddle');
    expect(DailySheets.titleFor(DateTime(2026, 12, 22)), 'Housing');
    expect(DailySheets.titleFor(DateTime(2027, 1, 1)), 'Rosette');
    expect(DailySheets.titleFor(DateTime(2027, 7, 4)), 'Collar');
    expect(const DailySheets().sheetFor(DateTime(2026, 12, 22)).title, 'Housing');
  });

  LevelPack pack(int chapter) => LevelPack.fromJson(
    (jsonDecode(File('assets/levels/ch${chapter.toString().padLeft(2, '0')}.json').readAsStringSync()) as Map).cast(),
  );

  test('chapters 6 to 8: longer each time, always a fair chance, easy to tap', () {
    double avg(LevelPack p, num Function(Level l) f) => p.levels.map(f).reduce((a, b) => a + b) / p.levels.length;
    for (var c = 6; c <= kBundledChapters; c++) {
      final now = pack(c), before = pack(c - 1);
      expect(avg(now, (l) => l.screws.length), greaterThan(avg(before, (l) => l.screws.length) + 2), reason: 'chapter $c screws');
      expect(avg(now, (l) => l.panels.length), greaterThan(avg(before, (l) => l.panels.length)), reason: 'chapter $c plates');
      for (final level in now.levels) {
        final a = Solver(Board(level), capacity: level.trayCapacity).analyze();
        // Hard by length, never one lucky path in a thousand.
        expect(a.randomWinProbability, greaterThanOrEqualTo(0.003), reason: level.code);
        if (level.id % 5 == 4) expect(a.randomWinProbability, greaterThanOrEqualTo(0.5), reason: '${level.code} is a breather');
        // 36 units apart: any part of a visible head (radius 13) is outside
        // every other screw's touch circle (radius 22).
        for (final s in level.screws) {
          for (final o in level.screws) {
            if (identical(s, o)) continue;
            expect(math.sqrt(math.pow(s.x - o.x, 2) + math.pow(s.y - o.y, 2)), greaterThanOrEqualTo(36), reason: '${level.code} ${s.id} ${o.id}');
          }
        }
      }
    }
  });

  test('hints on the longest sheets stay quick', () {
    for (final level in [...pack(7).levels, ...pack(8).levels]) {
      final engine = GameEngine(level);
      // Worst case: hints asked for after every step of a random walk.
      final rng = SeededRng(level.id);
      final watch = Stopwatch();
      while (engine.status == GameStatus.playing) {
        final free = [
          for (final s in level.screws)
            if (!engine.isRemoved(s.id) && engine.blockerOf(s.id) == null) s.id,
        ];
        engine.tap(free[rng.nextInt(free.length)]);
        watch
          ..reset()
          ..start();
        engine.planHint();
        watch.stop();
        expect(watch.elapsedMilliseconds, lessThan(500), reason: level.code);
      }
    }
  });

  test('DWG 004 and 005: the covered screw peeks out, and old saves still fit', () {
    for (final id in kScrewNudges.keys) {
      final level = pack(1).levels.firstWhere((l) => l.id == id);
      final plan = planFor(id);
      final original = const LevelGenerator()
          .generate(seed: seedFor(id), spec: plan.spec, id: id, code: codeFor(id), chapter: 1, title: titleFor(id))!
          .level;
      final board = Board(level), old = Board(original);
      expect(board.blockers, old.blockers, reason: 'same rules as the sheet players know');
      expect(hiddenScrews(level), 0, reason: level.code);
      for (final MapEntry(key: screwId, value: _) in kScrewNudges[id]!.entries) {
        final s = level.screws.firstWhere((s) => s.id == screwId);
        final cover = board.blockers[board.screwIndex[screwId]!].map((p) => level.panels[p].visualSignedDistance(s.x, s.y)).reduce(math.min);
        expect(cover, inInclusiveRange(1, kScrewOverlapRadius - kMinVisibleCover), reason: 'about half the head shows');
      }
      // A save made mid-sheet on the old layout resumes and can be finished.
      final engine = GameEngine(original);
      original.solution!.take(3).forEach(engine.tap);
      final save = SavedGame.fromJson((jsonDecode(jsonEncode(engine.save().toJson())) as Map).cast());
      expect(save.fits(level), isTrue);
      final resumed = GameEngine.restore(level, save);
      original.solution!.skip(3).forEach(resumed.tap);
      expect(resumed.status, GameStatus.won);
    }
  });

  // Chapter 1 should feel easy (owner's call). Sheet 12 once sat at 3.8%
  // random-win and was where players kept filling the tray; keep a floor so
  // a regeneration can't quietly bring a wall back.
  test('chapter 1 stays gentle: 40%+ random-win (trap lesson and finale 15%+)', () {
    final pack = LevelPack.fromJson(
      (jsonDecode(File('assets/levels/ch01.json').readAsStringSync()) as Map).cast(),
    );
    for (final level in pack.levels) {
      final a = Solver(Board(level), capacity: level.trayCapacity).analyze();
      // 17 is the trap lesson and 20 the chapter finale: hard on purpose.
      final floor = const {17, 20}.contains(level.id) ? 0.15 : 0.4;
      expect(a.randomWinProbability, greaterThanOrEqualTo(floor - 1e-9), reason: '${level.code} ${level.title}');
    }
  });

  test('a save that no longer fits its retuned sheet is not resumed', () {
    final pack = LevelPack.fromJson(
      (jsonDecode(File('assets/levels/ch01.json').readAsStringSync()) as Map).cast(),
    );
    final level = pack.levels.firstWhere((l) => l.id == 12);
    final fresh = GameEngine(level).save();
    expect(fresh.fits(level), isTrue);
    final json = fresh.toJson();
    final state = (json['state']! as Map).cast<String, Object?>();
    state['removed'] = ['P0-2']; // a screw the 1.1.0 sheet no longer has
    final stale = SavedGame.fromJson({...json, 'state': state});
    expect(stale.fits(level), isFalse);
  });
}
