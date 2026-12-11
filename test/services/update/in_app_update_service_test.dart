import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:screw_out/services/analytics/retention_events.dart';
import 'package:screw_out/services/update/in_app_update_service.dart';
import 'package:screw_out/services/update/update_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_play.dart';

void main() {
  late List<({String name, Map<String, Object?> params})> events;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    events = [];
  });

  InAppUpdateService service(FakePlay play, {bool enabled = true}) => InAppUpdateService(
    events: RetentionEvents((name, params) => events.add((name: name, params: params))),
    play: play,
    enabled: enabled,
  );

  List<String> stages() => [
    for (final e in events)
      if (e.name == 'play_update') [e.params['stage'], ?e.params['result']].join(':'),
  ];

  test('routine release resolves to the offer, one Play check per session', () async {
    final play = FakePlay(() async => info());
    final s = service(play);
    expect(await s.checkForUpdate(), UpdateFlow.offer);
    expect(await s.checkForUpdate(), UpdateFlow.offer);
    expect(play.checks, 1);
    expect(play.immediates, 0, reason: 'deciding never starts a flow');
  });

  test('errors, offline and a slow Play all mean nothing happens', () async {
    expect(await service(FakePlay(() async => throw Exception('offline'))).checkForUpdate(), UpdateFlow.none);
    expect(await service(FakePlay(() async => info(available: false))).checkForUpdate(), UpdateFlow.none);
  });

  test('disabled (debug, iOS) never asks Play', () async {
    final play = FakePlay(() async => info());
    expect(await service(play, enabled: false).checkForUpdate(), UpdateFlow.none);
    expect(await service(play, enabled: false).runRequiredUpdate(), isFalse);
    expect(play.checks, 0);
  });

  test('Update now runs the blocking flow; backing out of it snoozes', () async {
    final play = FakePlay(() async => info())..immediateResult = AppUpdateResult.userDeniedUpdate;
    final s = service(play);
    s.markOfferShown();
    await s.acceptOffer();
    expect(play.immediates, 1);
    expect(stages(), ['offered', 'accepted', 'immediate_result:userDeniedUpdate']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(InAppUpdateService.declinedAtKey), isNotNull);
    // The next session respects the snooze.
    expect(await service(FakePlay(() async => info())).checkForUpdate(), UpdateFlow.none);
  });

  test('Later snoozes for a day', () async {
    final s = service(FakePlay(() async => info()));
    await s.snoozeOffer();
    expect(stages(), ['snoozed']);
    expect(await service(FakePlay(() async => info())).checkForUpdate(), UpdateFlow.none);
    expect(await service(FakePlay(() async => info(priority: 4))).checkForUpdate(), UpdateFlow.immediate);
  });

  test('urgent, flexible fallback and auto-install are logged', () async {
    final play = FakePlay(() async => info());
    final s = service(play);
    await s.runUrgent();
    await s.runFlexibleFallback();
    play.installs.add(InstallStatus.downloaded);
    await Future<void>.delayed(Duration.zero);
    expect(s.updateReadyToInstall.value, isTrue);
    await s.installDownloaded();
    expect(play.completes, 1);
    expect(stages(), ['urgent', 'immediate_result:success', 'flexible_fallback', 'auto_completed:home']);
  });

  test('a failing immediate flow is logged as error', () async {
    final play = _ThrowingPlay(() async => info());
    await service(play).acceptOffer();
    expect(stages(), ['accepted', 'immediate_result:error']);
  });

  group('required update (dashboard minimum)', () {
    test('runs Play blocking flow when Play has the update', () async {
      final play = FakePlay(() async => info());
      expect(await service(play).runRequiredUpdate(), isTrue);
      expect(play.immediates, 1);
      expect(stages(), ['required:play', 'immediate_result:success']);
    });

    test('false when Play has nothing yet, so the store link opens', () async {
      final play = FakePlay(() async => info(available: false));
      expect(await service(play).runRequiredUpdate(), isFalse);
      expect(stages(), ['required:unavailable']);
    });

    test('a waiting download installs', () async {
      final play = FakePlay(() async => info(status: InstallStatus.downloaded));
      expect(await service(play).runRequiredUpdate(), isTrue);
      expect(play.completes, 1);
    });

    test('Play failing falls back to the store', () async {
      final play = FakePlay(() async => info())..immediateResult = AppUpdateResult.inAppUpdateFailed;
      expect(await service(play).runRequiredUpdate(), isFalse);
      expect(await service(FakePlay(() async => throw Exception('x'))).runRequiredUpdate(), isFalse);
    });
  });
}

class _ThrowingPlay extends FakePlay {
  _ThrowingPlay(super.answer);

  @override
  Future<AppUpdateResult> performImmediateUpdate() async => throw Exception('play broke');
}
