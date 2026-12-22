import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screw_out/screens/campaign/campaign_screen.dart';
import 'package:screw_out/screens/chapter_complete/chapter_complete_screen.dart';
import 'package:screw_out/screens/chapter_map/chapter_map_screen.dart';
import 'package:screw_out/screens/home/home_screen.dart';

import '../helpers/harness.dart';
import '../helpers/screen_harness.dart';

/// Chapters 6 to 8 on the screens that used to know five.
void main() {
  setUpAll(loadAppFonts);

  Future<void> show(WidgetTester tester, Widget screen, {required int cleared, Locale? locale}) async {
    useDesignFrame(tester);
    final env = (await tester.runAsync(() => ScreenEnv.create(cleared: cleared)))!;
    addTearDown(() => tester.runAsync(env.dispose));
    await tester.pumpWidget(env.wrap(screen, locale: locale ?? const Locale('en')));
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  bool onScreen(WidgetTester tester, Finder f) {
    final r = tester.getRect(f);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    return r.top >= 0 && r.bottom <= size.height && r.left >= 0 && r.right <= size.width;
  }

  testWidgets('home sends a player who finished sheet 100 to 101', (tester) async {
    await show(tester, HomeScreen(today: DateTime(2026, 10, 15)), cleared: 100);
    expect(find.text('Continue · DWG 101'), findsOneWidget);
    expect(find.text('Clockwork'), findsOneWidget);
    expect(find.text('100 / 160'), findsOneWidget);
  });

  testWidgets('the campaign opens at the current chapter', (tester) async {
    await show(tester, const CampaignScreen(), cleared: 130);
    expect(onScreen(tester, find.text('Mirror Works')), isTrue);
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('the chapter map shows the chip of a late chapter ($locale)', (tester) async {
      await show(tester, const ChapterMapScreen(chapter: 8), cleared: 141, locale: locale);
      expect(onScreen(tester, find.text('08')), isTrue);
    });
  }

  testWidgets('chapter 6 pays its bonus without an empty theme cell; chapter 5 still unlocks one', (tester) async {
    await show(tester, const ChapterCompleteScreen(chapter: 6), cleared: 120);
    expect(find.text('THEME UNLOCKED'), findsNothing);
    expect(find.text('Mirror Works'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, const ChapterCompleteScreen(chapter: 5), cleared: 100);
    expect(find.text('THEME UNLOCKED'), findsOneWidget);
    expect(find.text('Clockwork'), findsOneWidget);
  });
}
