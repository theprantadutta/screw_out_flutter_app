import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_result.dart';
import '../app_log.dart';
import 'app_release_policy.dart';

/// This session's answer from [AppReleaseService].
@immutable
class ReleaseCheck {
  const ReleaseCheck(this.prompt, {this.storeUrl, this.latestVersion});

  static const none = ReleaseCheck(UpdatePrompt.none);

  final UpdatePrompt prompt;

  /// Where the update button sends the player. Only set when [prompt] is
  /// not [UpdatePrompt.none], so a stale URL can never reach a sheet.
  final String? storeUrl;

  /// What the store is supposed to have, for the iOS notice.
  final String? latestVersion;
}

/// Compares this build with the release row the owner sets on the dashboard
/// (App releases, `GET /api/v1/app-release/{platform}`, anonymous, cached
/// for 5 minutes by the API). The rule is [AppReleasePolicy]:
///
/// * iOS: the optional notice (below `latest_version`) and the blocking
///   floor (below `minimum_supported_version`). No iTunes lookup.
/// * Android: only the floor; `latest_version` is ignored because Play's
///   own flow (InAppUpdateService) owns routine updates.
///
/// One check per process, 5 s timeout. A failed request, a disabled row or
/// anything unreadable is [ReleaseCheck.none]. The snooze stamp is
/// device-only state, so SharedPreferences.
class AppReleaseService {
  AppReleaseService({
    required this._fetch,
    Future<String> Function()? currentVersion,
    String? platform,
    bool? enabled,
  }) : _currentVersion = currentVersion ?? _packageVersion,
       _platform = platform ?? _devicePlatform(),
       _enabled = enabled ?? !kDebugMode;

  final Future<ApiResult<Map<String, dynamic>>> Function(String platform) _fetch;
  final Future<String> Function() _currentVersion;
  final String? _platform;
  final bool _enabled;

  static const declinedAtKey = 'app_release_declined_ms';
  static const timeout = Duration(seconds: 5);

  /// Used when the Android row has no store URL.
  static const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.pranta.screwout';

  static Future<String> _packageVersion() async => (await PackageInfo.fromPlatform()).version;

  static String? _devicePlatform() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => null,
    };
  }

  bool get isAndroid => _platform == 'android';

  /// This session's answer; later calls share it. Never throws.
  Future<ReleaseCheck> check() => _check ??= _run();
  Future<ReleaseCheck>? _check;

  Future<ReleaseCheck> _run() async {
    final platform = _platform;
    if (!_enabled || platform == null) return ReleaseCheck.none;
    try {
      final res = await _fetch(platform).timeout(timeout);
      final row = res.value;
      if (!res.isSuccess || row == null) return ReleaseCheck.none;

      final latest = row['latest_version'] as String?;
      final minimum = row['minimum_supported_version'] as String?;
      final url = row['store_url'] as String?;
      final current = await _currentVersion();

      final prefs = await SharedPreferences.getInstance();
      final declinedMs = prefs.getInt(declinedAtKey);
      final prompt = AppReleasePolicy.decide(
        enabled: row['enabled'] == true,
        currentVersion: current,
        latestVersion: latest,
        minimumSupportedVersion: minimum,
        sinceDeclined: declinedMs == null
            ? null
            : DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(declinedMs)),
        ignoreLatest: isAndroid,
      );
      AppLog.info('App release ($platform): current $current, latest $latest, minimum $minimum, ${prompt.name}');
      if (prompt == UpdatePrompt.none) return ReleaseCheck.none;

      final storeUrl = (url == null || url.trim().isEmpty) ? (isAndroid ? playStoreUrl : null) : url.trim();
      // Saying "update" with nowhere to send the player is worse than
      // saying nothing.
      if (storeUrl == null) return ReleaseCheck.none;
      return ReleaseCheck(prompt, storeUrl: storeUrl, latestVersion: latest?.trim());
    } on Object catch (e) {
      AppLog.warn('App release check failed: $e');
      return ReleaseCheck.none;
    }
  }

  /// "Later" on the iOS notice.
  Future<void> recordDeclined() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(declinedAtKey, DateTime.now().millisecondsSinceEpoch);
    } on Object catch (e) {
      AppLog.warn('Could not record the update snooze: $e');
    }
  }
}
