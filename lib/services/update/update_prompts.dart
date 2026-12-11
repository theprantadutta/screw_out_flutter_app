import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../router/routes.dart';
import '../../widgets/update_sheet.dart';
import '../analytics/retention_events.dart';
import '../app_log.dart';
import 'app_release_policy.dart';
import 'app_release_service.dart';
import 'in_app_update_service.dart';
import 'update_policy.dart';

/// Home's update prompts, first in line: once per session, after Home is up.
///
/// 1. The dashboard's minimum supported version ([AppReleaseService]). Below
///    it, a blocking "Update required" sheet that nothing gets past; nothing
///    else is shown this session.
/// 2. Android: Play's answer ([InAppUpdateService]): our "Update now / Later"
///    offer, an urgent blocking flow, the flexible fallback, or installing
///    a finished download. iOS: the dashboard's optional notice.
///
/// Sheets and Play's screens only ever go up on Home: if the player has
/// already moved on (into a sheet, the campaign, settings), the prompt
/// waits for the next time Home is on screen. Other Home prompts (the
/// notification soft-ask) wait for [settled] and skip the visit when it
/// says something was shown.
class UpdatePrompts {
  UpdatePrompts({
    required this._play,
    required this._release,
    this._events,
    Future<bool> Function(String url)? openUrl,
    this.settleDelay = const Duration(milliseconds: 700),
  }) : _openUrl = openUrl ?? _launch;

  final InAppUpdateService _play;
  final AppReleaseService _release;
  final RetentionEvents? _events;
  final Future<bool> Function(String url) _openUrl;

  /// Lets Home settle (first frame, entrance animation) before a sheet.
  final Duration settleDelay;

  late String Function() _path;
  late BuildContext? Function() _context;
  Listenable? _routes;
  bool _started = false;
  bool _requiredSheetUp = false;
  ReleaseCheck? _required;
  final _settled = Completer<bool>();

  /// Completes once the update prompts are done: true when one was shown
  /// this visit (or the build is blocked), false when there was nothing.
  Future<bool> get settled => _settled.future;
  bool get isSettled => _settled.isCompleted;

  /// True once this session found the build below the minimum supported
  /// version. Nothing else may pop over or behind the blocking sheet.
  bool get blocking => _required != null;

  /// [path]: the current route path; [routes] notifies on navigation;
  /// [context]: a context under the app's Navigator and Localizations.
  void attach({
    required String Function() path,
    required Listenable routes,
    required BuildContext? Function() context,
  }) {
    _path = path;
    _context = context;
    _routes = routes..addListener(_onRoute);
    _onRoute();
  }

  bool get _onHome => _path() == AppRoutes.home;

  void _onRoute() {
    if (!_onHome) return;
    if (!_started) {
      _started = true;
      unawaited(_run());
    } else if (_required != null && !_requiredSheetUp) {
      // The blocking sheet went away with the page under it (a deep link
      // replaced the stack): put it back as soon as Home is back.
      unawaited(_showRequired(_required!));
    }
  }

  void _settle(bool shown) {
    if (!_settled.isCompleted) _settled.complete(shown);
  }

  Future<void> _run() async {
    try {
      final releaseCheck = _release.check();
      final playCheck = _release.isAndroid ? _play.checkForUpdate() : Future.value(UpdateFlow.none);

      final release = await releaseCheck;
      if (release.prompt == UpdatePrompt.required) {
        _required = release;
        _settle(true);
        await _showRequired(release);
        return;
      }

      if (_release.isAndroid) {
        final flow = await playCheck;
        if (flow == UpdateFlow.none) return _settle(false);
        if (!await _waitForHome()) return _settle(false);
        switch (flow) {
          case UpdateFlow.none:
            break;
          case UpdateFlow.installDownloaded:
            await _play.installDownloaded();
          case UpdateFlow.immediate:
            await _play.runUrgent();
          case UpdateFlow.flexible:
            await _play.runFlexibleFallback();
          case UpdateFlow.offer:
            await _showOffer();
        }
        return _settle(flow != UpdateFlow.installDownloaded);
      }

      if (release.prompt == UpdatePrompt.optional) {
        if (!await _waitForHome()) return _settle(false);
        await _showNotice(release);
        return _settle(true);
      }
      _settle(false);
    } on Object catch (e) {
      AppLog.warn('Update prompts failed: $e');
      _settle(false);
    }
  }

  /// Waits until Home is on screen and has settled. False only when there
  /// is no context to show anything in.
  Future<bool> _waitForHome() async {
    while (true) {
      if (_onHome) {
        await Future<void>.delayed(settleDelay);
        if (_onHome) {
          final context = _context();
          return context != null && context.mounted;
        }
      }
      final next = Completer<void>();
      void listener() {
        if (!next.isCompleted) next.complete();
      }

      _routes?.addListener(listener);
      await next.future;
      _routes?.removeListener(listener);
    }
  }

  Future<void> _showOffer() async {
    final context = _context();
    if (context == null || !context.mounted) return;
    _play.markOfferShown();
    final accepted = await showUpdateSheet(context, kind: UpdateSheetKind.offer, play: _release.isAndroid);
    if (accepted == true) {
      await _play.acceptOffer();
    } else {
      await _play.snoozeOffer();
    }
  }

  Future<void> _showNotice(ReleaseCheck release) async {
    final context = _context();
    final url = release.storeUrl;
    if (context == null || !context.mounted || url == null) return;
    _events?.iosUpdate(IosUpdateStage.noticeShown);
    final updated = await showUpdateSheet(
      context,
      kind: UpdateSheetKind.notice,
      play: _release.isAndroid,
      version: release.latestVersion,
      onUpdate: () async {
        _events?.iosUpdate(IosUpdateStage.noticeStore);
        return _openUrl(url);
      },
    );
    if (updated != true) {
      _events?.iosUpdate(IosUpdateStage.noticeSnoozed);
      await _release.recordDeclined();
    }
  }

  Future<void> _showRequired(ReleaseCheck release) async {
    if (_requiredSheetUp) return;
    _requiredSheetUp = true;
    try {
      if (!await _waitForHome()) return;
      final context = _context();
      final url = release.storeUrl;
      if (context == null || !context.mounted || url == null) return;
      final android = _release.isAndroid;
      if (android) {
        _play.markRequiredShown();
      } else {
        _events?.iosUpdate(IosUpdateStage.requiredShown);
      }
      await showUpdateSheet(
        context,
        kind: UpdateSheetKind.required,
        play: _release.isAndroid,
        onUpdate: () async {
          // Android: Play's own blocking flow first (download, install and
          // restart without leaving the app); the listing when Play can't.
          if (android && await _play.runRequiredUpdate()) return true;
          if (!android) _events?.iosUpdate(IosUpdateStage.requiredStore);
          return _openUrl(url);
        },
      );
    } finally {
      _requiredSheetUp = false;
    }
  }

  static Future<bool> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      AppLog.warn('Could not open the store: $e');
      return false;
    }
  }

  @visibleForTesting
  void detach() => _routes?.removeListener(_onRoute);
}
