import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/core/network/api_result.dart';
import 'package:screw_out/l10n/app_localizations.dart';
import 'package:screw_out/router/routes.dart';
import 'package:screw_out/services/analytics/retention_events.dart';
import 'package:screw_out/services/update/app_release_service.dart';
import 'package:screw_out/services/update/in_app_update_service.dart';
import 'package:screw_out/services/update/update_prompts.dart';
import 'package:screw_out/widgets/update_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_play.dart';

final _navKey = GlobalKey<NavigatorState>();

Widget _host({Locale locale = const Locale('en'), Widget? home}) => MaterialApp(
  navigatorKey: _navKey,
  locale: locale,
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home ?? const Scaffold(body: SizedBox.expand()),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('update sheets', () {
    Future<Future<bool?>> open(
      WidgetTester tester,
      UpdateSheetKind kind, {
      bool play = true,
      Future<bool> Function()? onUpdate,
      Locale locale = const Locale('en'),
    }) async {
      await tester.pumpWidget(_host(locale: locale));
      final result = showUpdateSheet(
        _navKey.currentContext!,
        kind: kind,
        play: play,
        version: '1.4.0',
        onUpdate: onUpdate,
      );
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('offer: Update now resolves true', (tester) async {
      final result = await open(tester, UpdateSheetKind.offer);
      expect(find.text('A new version is ready'), findsOneWidget);
      expect(find.textContaining('Google Play downloads it'), findsOneWidget);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });

    testWidgets('offer: Later, the scrim and back all resolve to not now', (tester) async {
      var result = await open(tester, UpdateSheetKind.offer);
      await tester.tap(find.text('LATER'));
      await tester.pumpAndSettle();
      expect(await result, isFalse);

      result = await open(tester, UpdateSheetKind.offer);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await result, isNull);

      result = await open(tester, UpdateSheetKind.offer);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });

    testWidgets('notice: shows the version, closes once the store opened', (tester) async {
      var opened = 0;
      final result = await open(
        tester,
        UpdateSheetKind.notice,
        play: false,
        onUpdate: () async {
          opened++;
          return true;
        },
      );
      expect(find.textContaining('Version 1.4.0 is on the App Store'), findsOneWidget);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(await result, isTrue);
    });

    testWidgets('notice: a store that will not open keeps the sheet and says so', (tester) async {
      await open(tester, UpdateSheetKind.notice, play: false, onUpdate: () async => false);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Couldn't open the store"), findsOneWidget);
      expect(find.byType(UpdateSheet), findsOneWidget);
    });

    testWidgets('required: no Later, the scrim and back do nothing, it never closes', (tester) async {
      var taps = 0;
      await open(
        tester,
        UpdateSheetKind.required,
        play: false,
        onUpdate: () async {
          taps++;
          return true;
        },
      );
      expect(find.text('Update required'), findsOneWidget);
      expect(find.textContaining('from the App Store'), findsOneWidget);
      expect(find.text('LATER'), findsNothing);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(UpdateSheet), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateSheet), findsOneWidget);

      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.byType(UpdateSheet), findsOneWidget, reason: 'coming back from the store must not drop the player in');
    });

    testWidgets('required on Android names Google Play', (tester) async {
      await open(tester, UpdateSheetKind.required, onUpdate: () async => true);
      expect(find.textContaining('from Google Play'), findsOneWidget);
    });

    testWidgets('RTL (Arabic) and a long language lay out without overflow', (tester) async {
      for (final locale in const [Locale('ar'), Locale('de'), Locale('bn')]) {
        await open(tester, UpdateSheetKind.offer, locale: locale);
        expect(tester.takeException(), isNull, reason: '$locale');
        expect(find.byType(UpdateSheet), findsOneWidget);
        _navKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group('update prompts on Home', () {
    late List<({String name, Map<String, Object?> params})> events;
    late RetentionEvents retention;
    setUp(() {
      events = [];
      retention = RetentionEvents((name, params) => events.add((name: name, params: params)));
    });

    Map<String, dynamic> row({String latest = '1.3.0', String minimum = '1.0.0'}) => {
      'enabled': true,
      'latest_version': latest,
      'minimum_supported_version': minimum,
      'store_url': 'https://example.com/store',
    };

    ({UpdatePrompts prompts, ValueNotifier<String> path, List<String> opened}) build(
      String platform, {
      required Map<String, dynamic> release,
      FakePlay? play,
    }) {
      final path = ValueNotifier(AppRoutes.home);
      final opened = <String>[];
      final prompts = UpdatePrompts(
        play: InAppUpdateService(
          events: retention,
          play: play ?? FakePlay(() async => info(available: false)),
          enabled: true,
        ),
        release: AppReleaseService(
          fetch: (_) async => ApiResult.success(release),
          currentVersion: () async => '1.2.0',
          platform: platform,
          enabled: true,
        ),
        events: retention,
        openUrl: (url) async {
          opened.add(url);
          return true;
        },
        settleDelay: const Duration(milliseconds: 10),
      );
      return (prompts: prompts, path: path, opened: opened);
    }

    void attach(UpdatePrompts prompts, ValueNotifier<String> path) => prompts.attach(
      path: () => path.value,
      routes: path,
      context: () => _navKey.currentContext,
    );

    testWidgets('Android routine release: our offer, Later snoozes and settles as shown', (tester) async {
      await tester.pumpWidget(_host());
      final t = build('android', release: row(latest: '9.0.0'), play: FakePlay(() async => info()));
      attach(t.prompts, t.path);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateSheet), findsOneWidget, reason: 'one sheet: latest_version is ignored on Android');
      await tester.tap(find.text('LATER'));
      await tester.pumpAndSettle();
      expect(await t.prompts.settled, isTrue);
      expect(events.map((e) => e.params['stage']), ['offered', 'snoozed']);
    });

    testWidgets('waits for Home: nothing over a sheet in play', (tester) async {
      await tester.pumpWidget(_host());
      final t = build('ios', release: row());
      t.path.value = '/play/12';
      attach(t.prompts, t.path);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(UpdateSheet), findsNothing);
      t.path.value = AppRoutes.home;
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateSheet), findsOneWidget);
      expect(events.map((e) => e.params['stage']), ['notice_shown']);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(t.opened, ['https://example.com/store']);
      expect(events.map((e) => e.params['stage']), ['notice_shown', 'notice_store']);
    });

    testWidgets('below the minimum: blocking sheet, everything else waits behind it', (tester) async {
      await tester.pumpWidget(_host());
      final t = build('ios', release: row(minimum: '1.2.1'));
      attach(t.prompts, t.path);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('Update required'), findsOneWidget);
      expect(t.prompts.blocking, isTrue);
      expect(events.map((e) => e.params['stage']), ['required_shown']);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(t.opened, hasLength(1));
      expect(find.text('Update required'), findsOneWidget);
    });

    testWidgets('Android below the minimum: Play first, the store link when Play has nothing', (tester) async {
      await tester.pumpWidget(_host());
      final t = build('android', release: row(minimum: '1.2.1'));
      attach(t.prompts, t.path);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.textContaining('from Google Play'), findsOneWidget);
      await tester.tap(find.text('UPDATE NOW'));
      await tester.pumpAndSettle();
      expect(t.opened, ['https://example.com/store']);
      expect(events.map((e) => [e.params['stage'], e.params['result']].join(':')), [
        'required:shown',
        'required:unavailable',
      ]);
    });

    testWidgets('nothing to say: settles as not shown, no sheet', (tester) async {
      await tester.pumpWidget(_host());
      final t = build('ios', release: row(latest: '1.2.0'));
      attach(t.prompts, t.path);
      await tester.pumpAndSettle();
      expect(await t.prompts.settled, isFalse);
      expect(find.byType(UpdateSheet), findsNothing);
    });
  });
}
