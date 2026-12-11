import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/core/network/api_result.dart';
import 'package:screw_out/services/update/app_release_policy.dart';
import 'package:screw_out/services/update/app_release_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> row({
  bool enabled = true,
  String latest = '1.3.0',
  String minimum = '1.0.0',
  String? storeUrl = 'https://apps.apple.com/app/id1',
}) => {
  'platform': 'ios',
  'enabled': enabled,
  'latest_version': latest,
  'minimum_supported_version': minimum,
  'store_url': storeUrl,
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  AppReleaseService service(
    Future<ApiResult<Map<String, dynamic>>> Function(String) fetch, {
    String platform = 'ios',
    String current = '1.2.0',
  }) => AppReleaseService(fetch: fetch, currentVersion: () async => current, platform: platform, enabled: true);

  test('iOS behind the latest: notice with the store URL and version', () async {
    String? asked;
    final check = await service((p) async {
      asked = p;
      return ApiResult.success(row());
    }).check();
    expect(asked, 'ios');
    expect(check.prompt, UpdatePrompt.optional);
    expect(check.storeUrl, 'https://apps.apple.com/app/id1');
    expect(check.latestVersion, '1.3.0');
  });

  test('one request per session', () async {
    var calls = 0;
    final s = service((_) async {
      calls++;
      return ApiResult.success(row());
    });
    await s.check();
    await s.check();
    expect(calls, 1);
  });

  test('below the minimum: required', () async {
    final check = await service((_) async => ApiResult.success(row(minimum: '1.2.1'))).check();
    expect(check.prompt, UpdatePrompt.required);
  });

  test('Android ignores latest_version, and falls back to the Play listing', () async {
    final routine = await service(
      (_) async => ApiResult.success(row(latest: '9.0.0')),
      platform: 'android',
    ).check();
    expect(routine.prompt, UpdatePrompt.none);

    final floor = await service(
      (_) async => ApiResult.success(row(minimum: '1.2.1', storeUrl: '')),
      platform: 'android',
    ).check();
    expect(floor.prompt, UpdatePrompt.required);
    expect(floor.storeUrl, AppReleaseService.playStoreUrl);
  });

  test('iOS with no store URL says nothing', () async {
    final check = await service((_) async => ApiResult.success(row(minimum: '1.2.1', storeUrl: null))).check();
    expect(check.prompt, UpdatePrompt.none);
  });

  test('the snooze silences the notice but never the floor', () async {
    SharedPreferences.setMockInitialValues({
      AppReleaseService.declinedAtKey: DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
    });
    expect((await service((_) async => ApiResult.success(row())).check()).prompt, UpdatePrompt.none);
    expect(
      (await service((_) async => ApiResult.success(row(minimum: '1.2.1'))).check()).prompt,
      UpdatePrompt.required,
    );
  });

  test('recordDeclined writes the snooze', () async {
    await service((_) async => ApiResult.success(row())).recordDeclined();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(AppReleaseService.declinedAtKey), isNotNull);
  });

  test('failure, offline, disabled, garbage and errors all show nothing', () async {
    final failures = <Future<ApiResult<Map<String, dynamic>>> Function(String)>[
      (_) async => ApiResult.failed(ApiFailure.offlineOrTransport),
      (_) async => ApiResult.failed(ApiFailure.timeout),
      (_) async => ApiResult.success(row(enabled: false, minimum: '9.0.0')),
      (_) async => ApiResult.success({'enabled': true, 'minimum_supported_version': 42}),
      (_) async => throw StateError('boom'),
    ];
    for (final f in failures) {
      expect((await service(f).check()).prompt, UpdatePrompt.none);
    }
  });

  test('a request that never answers times out (5 s) to nothing', () {
    fakeAsync((async) {
      final never = Completer<ApiResult<Map<String, dynamic>>>();
      ReleaseCheck? result;
      service((_) => never.future).check().then((r) => result = r);
      async.elapse(const Duration(seconds: 4));
      expect(result, isNull);
      async.elapse(const Duration(seconds: 2));
      expect(result?.prompt, UpdatePrompt.none);
    });
  });

  test('no platform (web, desktop) or debug: nothing, no request', () async {
    var calls = 0;
    final s = AppReleaseService(
      fetch: (_) async {
        calls++;
        return ApiResult.success(row(minimum: '9.0.0'));
      },
      currentVersion: () async => '1.0.0',
      enabled: false,
      platform: 'ios',
    );
    expect((await s.check()).prompt, UpdatePrompt.none);
    expect(calls, 0);
  });
}
