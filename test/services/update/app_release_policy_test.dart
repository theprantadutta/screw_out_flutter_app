import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/services/update/app_release_policy.dart';

void main() {
  UpdatePrompt decide({
    bool enabled = true,
    String? current = '1.2.0',
    String? latest = '1.3.0',
    String? minimum = '1.0.0',
    Duration? declined,
    bool android = false,
  }) => AppReleasePolicy.decide(
    enabled: enabled,
    currentVersion: current,
    latestVersion: latest,
    minimumSupportedVersion: minimum,
    sinceDeclined: declined,
    ignoreLatest: android,
  );

  group('iOS', () {
    test('behind the latest: dismissible notice', () {
      expect(decide(), UpdatePrompt.optional);
    });

    test('on or past the latest: nothing', () {
      expect(decide(latest: '1.2.0'), UpdatePrompt.none);
      expect(decide(latest: '1.2'), UpdatePrompt.none, reason: '1.2 == 1.2.0');
      expect(decide(latest: '1.1.9'), UpdatePrompt.none);
    });

    test('below the minimum: blocking, whatever the snooze', () {
      expect(decide(minimum: '1.2.1'), UpdatePrompt.required);
      expect(decide(minimum: '1.3.0', declined: const Duration(minutes: 1)), UpdatePrompt.required);
    });

    test('exactly on the minimum is supported', () {
      expect(decide(minimum: '1.2.0', latest: '1.2.0'), UpdatePrompt.none);
    });

    test('the notice snoozes for 24 hours', () {
      expect(decide(declined: const Duration(hours: 2)), UpdatePrompt.none);
      expect(decide(declined: const Duration(hours: 24)), UpdatePrompt.optional);
      expect(decide(declined: const Duration(hours: -1)), UpdatePrompt.optional);
    });

    test('numeric ordering, not text', () {
      expect(decide(current: '1.9.0', latest: '1.10.0'), UpdatePrompt.optional);
      expect(decide(current: '1.10.0', latest: '1.9.0', minimum: '1.9.5'), UpdatePrompt.none);
    });
  });

  group('Android', () {
    test('latest_version is ignored: Play owns routine updates', () {
      expect(decide(android: true), UpdatePrompt.none);
      expect(decide(android: true, latest: '99.0.0'), UpdatePrompt.none);
    });

    test('only the minimum blocks', () {
      expect(decide(android: true, minimum: '1.2.1'), UpdatePrompt.required);
    });
  });

  group('every unknown shows nothing', () {
    test('disabled row', () {
      expect(decide(enabled: false, minimum: '9.0.0'), UpdatePrompt.none);
    });

    test('unreadable current version never locks anyone out', () {
      expect(decide(current: null, minimum: '9.0.0'), UpdatePrompt.none);
      expect(decide(current: '1.2.0-beta', minimum: '9.0.0'), UpdatePrompt.none);
      expect(decide(current: '', minimum: '9.0.0'), UpdatePrompt.none);
    });

    test('unreadable minimum or latest', () {
      expect(decide(minimum: 'garbage', latest: null), UpdatePrompt.none);
      expect(decide(minimum: null, latest: 'v2'), UpdatePrompt.none);
      expect(decide(minimum: 'garbage'), UpdatePrompt.optional, reason: 'a bad floor never blocks, the latest still counts');
    });
  });
}
