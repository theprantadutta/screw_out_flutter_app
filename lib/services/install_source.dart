import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_log.dart';

/// Where this copy of the app was installed from: a tag, never a gate.
/// Real people sideload, so nothing in the game, the ads or the store may
/// ever depend on it. It only labels numbers (the GA4 user property and
/// Crashlytics key `install_source`, and the telemetry batch), so our own
/// test builds and scanners can be filtered out of them.
///
/// Values: Android [play], [otherStore], [sideload]; iOS [appStore],
/// [testFlight]; anywhere, or when the platform will not say, [unknown].
/// They are wire values (API_CONTRACT section 9): don't rename them.
abstract final class InstallSource {
  static const play = 'play';
  static const otherStore = 'other_store';
  static const sideload = 'sideload';
  static const appStore = 'app_store';
  static const testFlight = 'testflight';
  static const unknown = 'unknown';

  static const defaultChannel = MethodChannel('screw_out/install_source');

  /// Asks MainActivity / AppDelegate. Never throws: any problem is [unknown].
  static Future<String> read({MethodChannel channel = defaultChannel, TargetPlatform? platform}) async {
    if (kIsWeb) return unknown;
    try {
      switch (platform ?? defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await channel.invokeMapMethod<String, Object?>('installSource');
          if (info == null) return unknown;
          return fromAndroid(
            installer: info['installer'] as String?,
            initiator: info['initiator'] as String?,
            packageSource: info['package_source'] as int?,
          );
        case TargetPlatform.iOS:
          final source = await channel.invokeMethod<String>('installSource');
          return source == appStore || source == testFlight ? source! : unknown;
        default:
          return unknown;
      }
    } on Object catch (e) {
      AppLog.warn('Install source check failed: $e');
      return unknown;
    }
  }

  /// [installer]: the installing package; null when nobody claims it, which
  /// is what `adb install` leaves. [initiator]: who started the install
  /// (Android 11+); adb gives itself away here even when it names a store as
  /// the installer (`adb install -i`). [packageSource]: the installer's own
  /// `PackageInstaller.PACKAGE_SOURCE_*` claim (Android 13+), used only for
  /// installers not listed here.
  @visibleForTesting
  static String fromAndroid({String? installer, String? initiator, int? packageSource}) {
    if (initiator == _shell) return sideload;
    if (installer == null || installer.isEmpty || _sideloaders.contains(installer)) return sideload;
    if (_playInstallers.contains(installer)) return play;
    if (_otherStores.contains(installer)) return otherStore;
    return switch (packageSource) {
      _packageSourceStore => otherStore,
      _packageSourceLocalFile || _packageSourceDownloadedFile => sideload,
      _ => unknown,
    };
  }

  static const _packageSourceStore = 2;
  static const _packageSourceLocalFile = 3;
  static const _packageSourceDownloadedFile = 4;

  static const _shell = 'com.android.shell';

  static const _playInstallers = {'com.android.vending', 'com.google.android.feedback'};

  /// The system screens that open an APK file, and adb.
  static const _sideloaders = {
    _shell,
    'com.android.packageinstaller',
    'com.google.android.packageinstaller',
    'com.miui.packageinstaller',
    'com.samsung.android.packageinstaller',
  };

  static const _otherStores = {
    'com.amazon.venezia', // Amazon Appstore
    'com.sec.android.app.samsungapps', // Galaxy Store
    'com.huawei.appmarket', // AppGallery
    'com.hihonor.appmarket', // Honor
    'com.xiaomi.mipicks', // GetApps
    'com.xiaomi.market', // Xiaomi (China)
    'com.oppo.market', // OPPO
    'com.heytap.market', // OPPO / realme / OnePlus
    'com.vivo.appstore', // vivo
    'com.bbk.appstore', // vivo (China)
    'com.transsnet.store', // Palm Store (Tecno, Infinix, itel)
    'com.tencent.android.qqdownloader', // Tencent MyApp
    'com.skt.skaf.A000Z00040', // ONE store
    'ru.vk.store', // RuStore
    'cm.aptoide.pt', // Aptoide
    'com.apkpure.aegon', // APKPure
    'com.uptodown', // Uptodown
    'com.aurora.store', // Aurora Store
  };
}
