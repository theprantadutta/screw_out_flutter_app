import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_log.dart';

/// Tells whether a robot is certainly driving the app: one of Google's
/// automated test devices (Firebase Test Lab, which also powers the Play
/// Console pre-launch report), a monkey test, or a device in Test Harness
/// Mode. Those install, tap around and uninstall: they must not count as
/// players in Analytics or Crashlytics, and must never request or click ads
/// (an AdMob invalid-traffic risk).
///
/// Android: read natively in MainActivity, from the documented system
/// setting `Settings.System "firebase.test.lab" == "true"`,
/// `ActivityManager.isUserAMonkey()` and, on Android 10+,
/// `ActivityManager.isRunningInUserTestHarness()`. No ordinary phone sets
/// any of them. Every other platform (and any channel error) answers false,
/// so a real player is never treated as a robot by mistake. Weaker hints
/// (where the app was installed from) only tag the numbers: InstallSource.
class TestLabDetector {
  TestLabDetector({this.channel = defaultChannel, bool? isAndroid})
    : _isAndroid = isAndroid ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static const defaultChannel = MethodChannel('screw_out/test_lab');

  final MethodChannel channel;
  final bool _isAndroid;
  Future<bool>? _result;

  /// Asked once per launch; later calls reuse the first answer.
  Future<bool> isTestLab() => _result ??= _query();

  Future<bool> _query() async {
    if (!_isAndroid) return false;
    try {
      final testLab = await channel.invokeMethod<bool>('isTestLab') ?? false;
      if (testLab) AppLog.info('Automated test device: analytics, crash reports and ads off');
      return testLab;
    } on Object catch (e) {
      AppLog.warn('Test Lab check failed, assuming a real device: $e');
      return false;
    }
  }
}
