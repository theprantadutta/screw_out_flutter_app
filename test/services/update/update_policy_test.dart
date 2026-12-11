import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/services/update/update_policy.dart';

void main() {
  UpdateFlow decide({
    bool available = true,
    int priority = 0,
    bool immediate = true,
    bool flexible = true,
    Duration? declined,
    bool downloaded = false,
  }) => UpdatePolicy.decide(
    updateAvailable: available,
    priority: priority,
    immediateAllowed: immediate,
    flexibleAllowed: flexible,
    sinceDeclined: declined,
    downloaded: downloaded,
  );

  test('nothing available, nothing to do', () {
    expect(decide(available: false), UpdateFlow.none);
    expect(decide(available: false, priority: 5), UpdateFlow.none);
  });

  test('a routine release is offered with our own sheet, not a background download', () {
    expect(decide(), UpdateFlow.offer);
    expect(decide(priority: 3), UpdateFlow.offer);
  });

  test('"Later" snoozes the offer for 24 hours', () {
    expect(decide(declined: const Duration(hours: 3)), UpdateFlow.none);
    expect(decide(declined: const Duration(hours: 23, minutes: 59)), UpdateFlow.none);
    expect(decide(declined: const Duration(hours: 24)), UpdateFlow.offer);
    expect(decide(declined: const Duration(days: 3)), UpdateFlow.offer);
  });

  test('a snooze stamp in the future (clock moved back) does not silence it forever', () {
    expect(decide(declined: const Duration(hours: -5)), UpdateFlow.offer);
  });

  test('priority 4 and up runs the blocking flow without asking, even when snoozed', () {
    expect(decide(priority: 4), UpdateFlow.immediate);
    expect(decide(priority: 5, declined: const Duration(minutes: 5)), UpdateFlow.immediate);
  });

  test('urgent but Play will not run the blocking flow: background download', () {
    expect(decide(priority: 5, immediate: false), UpdateFlow.flexible);
  });

  test('flexible only as a fallback when the blocking flow is not allowed', () {
    expect(decide(immediate: false), UpdateFlow.flexible);
    expect(decide(immediate: false, declined: const Duration(hours: 1)), UpdateFlow.none);
    expect(decide(immediate: false, flexible: false), UpdateFlow.none);
  });

  test('a finished download installs first, whatever else Play says', () {
    expect(decide(downloaded: true), UpdateFlow.installDownloaded);
    expect(decide(downloaded: true, available: false), UpdateFlow.installDownloaded);
    expect(decide(downloaded: true, declined: const Duration(minutes: 1)), UpdateFlow.installDownloaded);
  });
}
