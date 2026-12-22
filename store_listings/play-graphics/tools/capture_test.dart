// Renders real game screens for the store screenshots, no device needed:
// phone (1080 x 2340) and tablet (1600 x 2680, the app's BpTabletScale layout). Not part of the suite:
//   flutter test store_listings/play-graphics/tools/capture_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/game/level/level_pack.dart';
import 'package:screw_out/presentation/bloc/game/game_cubit.dart';
import 'package:screw_out/screens/chapter_map/chapter_map_screen.dart';
import 'package:screw_out/screens/daily/daily_screen.dart';
import 'package:screw_out/screens/gameplay/gameplay_screen.dart';
import 'package:screw_out/screens/themes/themes_screen.dart';
import 'package:screw_out/services/cosmetics.dart';
import 'package:screw_out/widgets/bp/bp_tablet_scale.dart';

import '../../../test/helpers/harness.dart';
import '../../../test/helpers/screen_harness.dart';

LevelPack _pack(int chapter) =>
    LevelPack.fromJson((jsonDecode(File('assets/levels/ch0$chapter.json').readAsStringSync()) as Map).cast());

void main() {
  setUpAll(loadAppFonts);

  // A 601 x 1007 dp tablet (Galaxy Tab A9) or a 360 x 780 dp phone.
  void frame(WidgetTester tester, {required bool tablet}) {
    useDesignFrame(tester);
    final ratio = tablet ? 1600 / 601 : 3.0;
    final padding = tablet ? const FakeViewPadding(top: 90, bottom: 50) : const FakeViewPadding(top: 114, bottom: 60);
    tester.view.physicalSize = tablet ? const Size(1600, 2680) : const Size(1080, 2340);
    tester.view.devicePixelRatio = ratio;
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
  }

  const shot = Key('shot');
  Widget scaled(Widget child) => RepaintBoundary(key: shot, child: BpTabletScale(child: child));

  // Golden files are saved at 1x (360 px wide); the store needs full pixels.
  Future<void> save(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('store_listings/play-graphics/captures/$name.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  // name: sheet, theme, screws taken from the solver's solution, hint shown
  const boards = <String, (int, String, int, bool)>{
    'sheet-24': (24, 'blueprint', 0, false),
    'sheet-85': (85, 'blueprint', 0, false),
    'sheet-93': (93, 'blueprint', 4, false),
    'sheet-90': (90, 'blueprint', 2, false),
    'sheet-65': (65, 'blueprint', 0, true),
    'sheet-81': (81, 'blueprint', 0, false),
  };

  for (final tablet in [false, true]) {
    final prefix = tablet ? 'tablet-' : '';

    for (final MapEntry(key: name, value: (sheet, theme, moves, hint)) in boards.entries) {
      testWidgets('$prefix$name', (tester) async {
        frame(tester, tablet: tablet);
        final level = _pack((sheet - 1) ~/ 20 + 1).levels.firstWhere((l) => l.id == sheet);
        final cubit = GameCubit(level: level, host: FakeHost());
        await tester.pumpWidget(
          appShell(
            child: scaled(
              BlocProvider.value(
                value: cubit,
                child: GameplayScreen(
                  coins: 860,
                  adAvailable: true,
                  theme: Cosmetics.themes.firstWhere((t) => t.id == theme),
                  callbacks: GameplayCallbacks(onExit: () {}, onNext: (_) {}, onReplay: () {}, nextLabel: 'Next sheet'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final id in level.solution!.take(moves)) {
          cubit.tapScrew(id);
          await tester.pumpAndSettle();
        }
        if (hint) {
          cubit.requestHint();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
        }
        await save(tester, '$prefix$name');
        await tester.pumpAndSettle();
      });
    }

    Future<void> screen(WidgetTester tester, Widget child, String name, Future<ScreenEnv> Function() env) async {
      frame(tester, tablet: tablet);
      final e = (await tester.runAsync(env))!;
      addTearDown(() => tester.runAsync(e.dispose));
      await tester.pumpWidget(e.wrap(scaled(child)));
      await settle(tester);
      await save(tester, '$prefix$name');
    }

    testWidgets('${prefix}daily', (t) => screen(t, DailyScreen(now: DateTime(2026, 12, 18)), 'daily',
        () => ScreenEnv.create(dailyDone: {20261214, 20261215, 20261216, 20261217})));
    testWidgets('${prefix}themes', (t) => screen(t, const ThemesScreen(), 'themes', () => ScreenEnv.create(coins: 1240)));
    testWidgets('${prefix}map', (t) => screen(t, const ChapterMapScreen(chapter: 3), 'map',
        () => ScreenEnv.create(cleared: 52, mastered: 40)));
  }
}
