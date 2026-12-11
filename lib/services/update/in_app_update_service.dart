import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/retention_events.dart';
import '../app_log.dart';
import 'update_policy.dart';

/// The Play calls, behind a seam so the service can be tested without the
/// plugin's method channel.
class PlayUpdateApi {
  const PlayUpdateApi();

  Future<AppUpdateInfo> checkForUpdate() => InAppUpdate.checkForUpdate();
  Future<AppUpdateResult> performImmediateUpdate() => InAppUpdate.performImmediateUpdate();
  Future<AppUpdateResult> startFlexibleUpdate() => InAppUpdate.startFlexibleUpdate();
  Future<void> completeFlexibleUpdate() => InAppUpdate.completeFlexibleUpdate();
  Stream<InstallStatus> get installUpdateListener => InAppUpdate.installUpdateListener;
}

/// Play Store in-app updates (Android, release builds), ported from Snake
/// Classic. ONE check per process, started by Home's update prompts
/// (UpdatePrompts) once Home is up, never during the bootstrap. The check
/// only decides ([UpdatePolicy]); everything that shows something runs on
/// Home, never over a sheet in play:
///
/// * [UpdateFlow.offer] (routine release): our "Update now / Later" sheet.
///   "Update now" is [acceptOffer], Play's blocking flow: download with
///   progress, then Play installs and restarts the app itself. "Later" is
///   [snoozeOffer] (24 h).
/// * [UpdateFlow.immediate] (priority >= 4): [runUrgent], the blocking flow
///   straight away, ignoring the snooze.
/// * [UpdateFlow.flexible] (Play won't run the blocking flow):
///   [runFlexibleFallback]. A finished download raises
///   [updateReadyToInstall] (Home's chip) and installs at the next launch.
/// * [UpdateFlow.installDownloaded]: [installDownloaded], at launch on Home.
///   Deliberately NOT when the app goes to the background: a rewarded ad or
///   a paused sheet also backgrounds the app, and the install kills it.
///
/// The dashboard's minimum supported version runs [runRequiredUpdate] from
/// the blocking sheet. Any error, timeout or offline check means nothing
/// happens. The snooze stamp is device-only state, so SharedPreferences.
class InAppUpdateService {
  InAppUpdateService({this._events, this._play = const PlayUpdateApi(), bool? enabled})
    : _enabled = enabled ?? (!kDebugMode && !kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final RetentionEvents? _events;
  final PlayUpdateApi _play;
  final bool _enabled;

  static const declinedAtKey = 'in_app_update_declined_ms';
  static const checkTimeout = Duration(seconds: 5);

  StreamSubscription<InstallStatus>? _installSub;

  /// A background (flexible) download finished and only needs a restart.
  final ValueNotifier<bool> updateReadyToInstall = ValueNotifier(false);

  /// Check once per session; later calls share the answer. Never throws.
  Future<UpdateFlow> checkForUpdate() => _check ??= _runCheck();
  Future<UpdateFlow>? _check;

  Future<UpdateFlow> _runCheck() async {
    if (!_enabled) return UpdateFlow.none;
    try {
      final info = await _play.checkForUpdate().timeout(checkTimeout);
      final prefs = await SharedPreferences.getInstance();
      final declinedMs = prefs.getInt(declinedAtKey);
      final flow = UpdatePolicy.decide(
        updateAvailable: info.updateAvailability == UpdateAvailability.updateAvailable,
        priority: info.updatePriority,
        immediateAllowed: info.immediateUpdateAllowed,
        flexibleAllowed: info.flexibleUpdateAllowed,
        sinceDeclined: declinedMs == null
            ? null
            : DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(declinedMs)),
        downloaded: info.installStatus == InstallStatus.downloaded,
      );
      AppLog.info('In-app update: ${info.updateAvailability.name}, priority ${info.updatePriority}, flow ${flow.name}');
      return flow;
    } on Object catch (e) {
      AppLog.warn('In-app update check failed: $e');
      return UpdateFlow.none;
    }
  }

  /// Our offer sheet is on screen (logged here, not at decision time, so
  /// `offered` counts players who actually saw it).
  void markOfferShown() => _events?.playUpdate(PlayUpdateStage.offered);

  /// "Update now": Play's blocking flow.
  Future<void> acceptOffer() async {
    _events?.playUpdate(PlayUpdateStage.accepted);
    await _runImmediate();
  }

  /// "Later" (or the scrim, or back).
  Future<void> snoozeOffer() async {
    _events?.playUpdate(PlayUpdateStage.snoozed);
    await _recordDeclined();
  }

  /// An urgent release: the blocking flow without asking.
  Future<void> runUrgent() async {
    _events?.playUpdate(PlayUpdateStage.urgent);
    await _runImmediate();
  }

  /// A download from an earlier session: install it now (Play restarts).
  Future<void> installDownloaded() async {
    updateReadyToInstall.value = true;
    _events?.playUpdate(PlayUpdateStage.autoCompleted, result: 'home');
    await completeUpdate();
  }

  /// The blocking Play flow. On success Play installs and restarts the app,
  /// so this rarely returns; it does when the player backs out of Play's
  /// screen (snoozed like "Later") or the flow fails.
  Future<void> _runImmediate() async {
    try {
      final result = await _play.performImmediateUpdate();
      AppLog.info('Immediate update: ${result.name}');
      _events?.playUpdate(PlayUpdateStage.immediateResult, result: result.name);
      if (result == AppUpdateResult.userDeniedUpdate) await _recordDeclined();
    } on Object catch (e) {
      AppLog.warn('Immediate update failed: $e');
      _events?.playUpdate(PlayUpdateStage.immediateResult, result: 'error');
    }
  }

  /// Fallback: Play downloads in the background. "No thanks" on Play's
  /// small dialog is remembered for [UpdatePolicy.snooze].
  Future<void> runFlexibleFallback() async {
    _events?.playUpdate(PlayUpdateStage.flexibleFallback);
    _installSub ??= _play.installUpdateListener.listen(
      (status) {
        if (status == InstallStatus.downloaded) {
          updateReadyToInstall.value = true;
        } else if (status == InstallStatus.installed ||
            status == InstallStatus.failed ||
            status == InstallStatus.canceled) {
          updateReadyToInstall.value = false;
        }
      },
      onError: (Object e) => AppLog.warn('In-app update status failed: $e'),
    );
    try {
      final result = await _play.startFlexibleUpdate();
      AppLog.info('Flexible update: ${result.name}');
      if (result == AppUpdateResult.userDeniedUpdate) await _recordDeclined();
    } on Object catch (e) {
      AppLog.warn('Flexible update failed to start: $e');
    }
  }

  /// The blocking "Update required" sheet's button (dashboard minimum).
  /// Runs Play's blocking flow regardless of snoozes or priority. False
  /// when Play can't run it (no update visible to this device yet, flow not
  /// allowed, an error), so the caller opens the store listing instead.
  Future<bool> runRequiredUpdate() async {
    if (!_enabled) return false;
    try {
      final info = await _play.checkForUpdate().timeout(checkTimeout);
      if (info.installStatus == InstallStatus.downloaded) {
        _events?.playUpdate(PlayUpdateStage.required, result: 'downloaded');
        await completeUpdate();
        return true;
      }
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.immediateUpdateAllowed) {
        _events?.playUpdate(PlayUpdateStage.required, result: 'unavailable');
        return false;
      }
      _events?.playUpdate(PlayUpdateStage.required, result: 'play');
      final result = await _play.performImmediateUpdate();
      AppLog.info('Required update: ${result.name}');
      _events?.playUpdate(PlayUpdateStage.immediateResult, result: result.name);
      return result != AppUpdateResult.inAppUpdateFailed;
    } on Object catch (e) {
      AppLog.warn('Required update failed: $e');
      _events?.playUpdate(PlayUpdateStage.required, result: 'error');
      return false;
    }
  }

  /// The blocking sheet for the dashboard minimum is on screen.
  void markRequiredShown() => _events?.playUpdate(PlayUpdateStage.required, result: 'shown');

  Future<void> _recordDeclined() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(declinedAtKey, DateTime.now().millisecondsSinceEpoch);
    } on Object catch (e) {
      AppLog.warn('Could not record the update snooze: $e');
    }
  }

  /// Applies a downloaded flexible update; Play restarts the app.
  Future<void> completeUpdate() async {
    try {
      await _play.completeFlexibleUpdate();
    } on Object catch (e) {
      AppLog.warn('Completing the update failed: $e');
      updateReadyToInstall.value = false;
    }
  }
}
