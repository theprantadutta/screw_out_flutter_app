import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/data/database/app_database.dart';
import 'package:screw_out/game/generator/curriculum.dart';
import 'package:screw_out/l10n/app_localizations.dart';
import 'package:screw_out/l10n/content_l10n.dart';
import 'package:screw_out/presentation/bloc/game/game_host.dart';
import 'package:screw_out/services/level_repository.dart';
import 'package:screw_out/services/progress_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.initializeDefaults();
  });
  tearDown(() => db.close());

  test('all 160 sheets load offline; a stored download never replaces a bundled chapter', () async {
    final first = LevelRepository(db);
    await first.load();
    expect(first.chapterCount, 8);
    expect(first.totalLevels, 160);
    final bundled = first.level(101)!.title;

    final stale = first.pack(6)!.toJson()
      ..['version'] = 9
      ..['name'] = 'Old download'
      ..['levels'] = [
        for (final l in first.pack(6)!.levels) {...l.toJson(), 'title': 'Old'},
      ];
    await db.into(db.levelPacks).insert(
      LevelPacksCompanion.insert(chapter: const Value(6), version: 9, json: jsonEncode(stale), downloadedAt: DateTime.utc(2026)),
    );
    final second = LevelRepository(db);
    await second.load();
    expect(second.pack(6)!.name, 'Clockwork');
    expect(second.level(101)!.title, bundled);
  });

  test('a player who finished sheet 100 goes on to 101, and chapter 6 pays its bonus', () async {
    final repo = LevelRepository(db);
    await repo.load();
    final service = ProgressService(db);
    await service.debugMarkCleared(100);
    expect((await service.snapshot()).currentLevel, 101);

    await service.debugMarkCleared(119);
    final reward = await service.recordClear(
      LevelResult(
        level: repo.level(120)!,
        moves: 21,
        elapsed: const Duration(minutes: 1),
        mastered: false,
        usedHint: false,
        restarted: false,
        rescued: false,
        isDaily: false,
      ),
    );
    expect(reward.chapterCompleted, 6);
    expect(reward.coins, Rewards.firstClear(6) + Rewards.chapterBonus);
    expect((await service.snapshot()).currentLevel, 121);
  });

  test('every language names every sheet, chapter and objective, without repeats in chapters 6 to 8', () async {
    final repo = LevelRepository(db);
    await repo.load();
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    for (final locale in AppLocalizations.supportedLocales) {
      final l = await AppLocalizations.delegate.load(locale);
      final titles = [for (final t in kSheetTitles) l.sheetTitle(t)];
      for (var i = 100; i < titles.length; i++) {
        expect(titles.where((t) => t == titles[i]), hasLength(1), reason: '$locale "${titles[i]}"');
        expect(titles[i].length, lessThanOrEqualTo(24), reason: '$locale "${titles[i]}"');
      }
      for (var c = 6; c <= kBundledChapters; c++) {
        final info = chapterInfo(c);
        expect(l.chapterName(c, packName: info.name), isNotEmpty);
        if (locale.languageCode != 'en') {
          expect(l.chapterName(c), isNot(en.chapterName(c)), reason: '$locale chapter $c');
          expect(l.chapterGoal(c), isNot(en.chapterGoal(c)), reason: '$locale chapter $c');
          expect(l.chapterPitch(c), isNot(en.chapterPitch(c)), reason: '$locale chapter $c');
          final opening = repo.level((c - 1) * kLevelsPerChapter + 1)!;
          expect(l.levelObjective(opening), isNot(en.levelObjective(opening)), reason: '$locale ${opening.code}');
        }
      }
      for (final mechanic in kMechanicLabels.keys) {
        expect(l.mechanicLabel(mechanic), isNotNull, reason: mechanic);
      }
    }
    // The curriculum's English and the ARB say the same thing.
    for (final info in kChapters) {
      expect(en.chapterName(info.number), info.name);
      expect(en.chapterGoal(info.number), info.goal);
      expect(en.chapterPitch(info.number), info.pitch);
    }
    for (final t in kSheetTitles) {
      expect(en.sheetTitle(t), t);
    }
  });
}
