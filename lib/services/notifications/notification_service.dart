// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/network/api_service.dart';
import '../../core/network/install_identity.dart';
import '../../l10n/app_locales.dart';
import '../../l10n/app_localizations.dart';
import '../analytics/retention_events.dart';
import '../app_log.dart';
import '../ports.dart';
import '../user_service.dart';
import 'notification_primer.dart';
import '../welcome_gift.dart';
import 'reminder_plan.dart';

/// FCM + local notifications (ported from snake-classic).
///
/// * The FCM token is fetched at startup **without** a permission prompt; the
///   OS prompt only follows the in-app soft-ask (after the 3rd cleared sheet).
/// * `POST /users/register-token` on every launch (it is also the activity
///   heartbeat) and on token refresh - after a backend identity exists.
/// * Deep links come from `data.nav_route` (never `route`), held until the
///   app is ready.
/// * A local 19:00 reminder is the offline fallback for the daily sheet; the
///   server's reminder covers players with a backend session.
/// * New players also get a local comeback reminder about a day after they
///   last played, during their first week ([ReminderPlan]).
class NotificationService implements ReminderAsk {
  NotificationService({required ApiService api, required UserService user, AnalyticsPort? analytics})
    : _api = api,
      _user = user,
      _retention = analytics == null ? null : RetentionEvents.of(analytics);

  final ApiService _api;
  final UserService _user;
  final RetentionEvents? _retention;

  /// GA4 `notification_permission` placement of the soft-ask.
  static const primerPlacement = 'third_clear';
  static const cardPlacement = 'result_card';

  static const channelId = 'screw_out_notifications';
  static const _channelName = 'Screw Out';
  static const _smallIcon = 'ic_notification';
  static const _reminderId = 1901;
  static const _comebackId = 1902;
  static const _primerAskedKey = 'notif_primer_asked';
  static const _lastTokenKey = 'fcm_last_registered_token';

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  String? _token;
  String? _pendingRoute;
  bool _appReady = false;

  /// Channel description in Android's notification settings: a system
  /// screen, so it follows the device language rather than the app's.
  late final String _channelDescription =
      lookupAppLocalizations(resolveAppLocale(null)).notificationChannelDescription;

  /// Set by main once the router exists.
  void Function(String route)? navigate;

  static bool get _mobile => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (_initialized || !_mobile) return;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_smallIcon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => _routeFromPayload(r.payload, coldStart: false),
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            AndroidNotificationChannel(
              channelId,
              _channelName,
              description: _channelDescription,
              importance: Importance.high,
            ),
          );

      final fm = FirebaseMessaging.instance;
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openedPush(m, coldStart: false));
      // firebase_messaging 17 deprecates the token API in favour of
      // register()/onRegistered, which yield an installation ID for the
      // direct-send API. The backend sends to FCM tokens via the Admin SDK,
      // so stay on tokens until the server moves to direct-send.
      // ignore: deprecated_member_use
      fm.onTokenRefresh.listen((t) {
        _token = t;
        unawaited(registerToken());
      });
      final initial = await fm.getInitialMessage();
      if (initial != null) _openedPush(initial, coldStart: true);
      // ignore: deprecated_member_use
      _token = await fm.getToken().timeout(const Duration(seconds: 10), onTimeout: () => null);
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _routeFromPayload(launch?.notificationResponse?.payload, coldStart: true);
      }
      unawaited(_reportPermissionState());
    } on Object catch (e) {
      AppLog.warn('Notifications init failed: $e');
    }
  }

  void _openedPush(RemoteMessage m, {required bool coldStart}) {
    final retention = _retention;
    if (retention != null) reportPushOpened(retention, m.data, coldStart: coldStart, sentAt: m.sentTime);
    _route(m.data);
  }

  /// GA4 `push_opened` for a tapped notification. [data] is the FCM data
  /// or the local payload: `type` names it; `fire_at` (local reminders) or
  /// `sent_ms` (FCM shown in the foreground) dates it when [sentAt] is
  /// unknown.
  @visibleForTesting
  static void reportPushOpened(
    RetentionEvents events,
    Map<String, dynamic> data, {
    required bool coldStart,
    DateTime? sentAt,
    DateTime? now,
  }) {
    final type = data['type'];
    final pushType = type is String && type.isNotEmpty
        ? (type.length > RetentionEvents.maxStringLength ? type.substring(0, RetentionEvents.maxStringLength) : type)
        : 'unknown';
    final stamp = int.tryParse('${data['fire_at'] ?? data['sent_ms'] ?? ''}');
    final at = sentAt ?? (stamp == null ? null : DateTime.fromMillisecondsSinceEpoch(stamp));
    final age = at == null ? null : (now ?? DateTime.now()).difference(at).inMinutes;
    events.pushOpened(pushType: pushType, coldStart: coldStart, ageMinutes: age == null || age < 0 ? null : age);
  }

  /// The router is ready - deliver any held deep link.
  void markAppReady() {
    _appReady = true;
    final r = _pendingRoute;
    _pendingRoute = null;
    if (r != null) navigate?.call(r);
  }

  void _route(Map<String, dynamic> data) {
    final route = data['nav_route'];
    if (route is! String || !route.startsWith('/')) return;
    // `/store` has no screen of its own: settings holds purchases.
    final target = route == '/store' ? '/settings' : route;
    if (_appReady && navigate != null) {
      navigate!(target);
    } else {
      _pendingRoute = target;
    }
  }

  void _routeFromPayload(String? payload, {required bool coldStart}) {
    if (payload == null) return;
    try {
      final data = (jsonDecode(payload) as Map).cast<String, dynamic>();
      final retention = _retention;
      if (retention != null) reportPushOpened(retention, data, coldStart: coldStart);
      _route(data);
    } on Object {
      // ignore malformed payload
    }
  }

  Future<void> _onForegroundMessage(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    await _local.show(
      id: m.hashCode & 0x7FFFFFFF,
      title: n.title,
      body: n.body,
      notificationDetails: _details,
      payload: jsonEncode({...m.data, 'sent_ms': ?m.sentTime?.millisecondsSinceEpoch}),
    );
  }

  NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    ),
    iOS: const DarwinNotificationDetails(),
  );

  // ------------------------------------------------------- registration

  Future<bool> areNotificationsEnabled() async {
    if (!_mobile) return false;
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } on Object {
      return false;
    }
  }

  /// Registers the FCM token with the API. Guests who allowed notifications
  /// get a silent anonymous backend identity first.
  Future<void> registerToken() async {
    final token = _token;
    if (token == null) return;
    if (!_api.isAuthenticated) {
      if (!await areNotificationsEnabled()) return;
      if (!await _user.ensureBackendIdentityForPush()) return;
    }
    final r = await _api.registerToken(token, InstallIdentity.platformName);
    if (r.isSuccess) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastTokenKey, token);
    }
  }

  /// OS permission prompt (after the soft-ask said yes).
  Future<bool> requestPermission() async {
    if (!_mobile) return false;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      final ok = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      }
      if (ok) unawaited(registerToken());
      return ok;
    } on Object catch (e) {
      AppLog.warn('Permission request failed: $e');
      return false;
    }
  }

  // ------------------------------------------------------------ primer

  /// Shows the soft-ask once, when [clearedSheets] ≥ 3 and the OS has not
  /// already granted permission.
  Future<void> maybeShowPrimer(BuildContext context, {required int clearedSheets}) async {
    if (!_mobile || clearedSheets < 3) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_primerAskedKey) == true) return;
    if (await areNotificationsEnabled()) {
      await prefs.setBool(_primerAskedKey, true);
      return;
    }
    await prefs.setBool(_primerAskedKey, true);
    if (!context.mounted) return;
    await runPermissionFlow(
      events: _retention,
      placement: primerPlacement,
      softAsk: () => showNotificationPrimer(context),
      osRequest: requestPermission,
    );
    unawaited(_reportPermissionState());
  }

  @override
  Future<bool> canAsk() async {
    if (!_mobile || !_initialized) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_primerAskedKey) != true && !await areNotificationsEnabled();
  }

  /// The offer on the card replaces the soft-ask sheet: nobody gets both.
  @override
  Future<void> offerShown() async {
    await (await SharedPreferences.getInstance()).setBool(_primerAskedKey, true);
    _retention?.notificationPermission(stage: 'soft_shown', placement: cardPlacement);
  }

  @override
  Future<bool> accept() async {
    _retention?.notificationPermission(stage: 'soft_accepted', placement: cardPlacement);
    final granted = await requestPermission();
    _retention?.notificationPermission(stage: granted ? 'os_granted' : 'os_denied', placement: cardPlacement);
    unawaited(_reportPermissionState());
    return granted;
  }

  /// Soft-ask, then the OS prompt if the player said yes, with every step
  /// logged as GA4 `notification_permission`. Returns whether the OS
  /// granted permission (false when the soft-ask was declined).
  @visibleForTesting
  static Future<bool> runPermissionFlow({
    required RetentionEvents? events,
    required String placement,
    required Future<bool?> Function() softAsk,
    required Future<bool> Function() osRequest,
  }) async {
    events?.notificationPermission(stage: 'soft_shown', placement: placement);
    final yes = await softAsk();
    if (yes != true) {
      events?.notificationPermission(stage: 'soft_declined', placement: placement);
      return false;
    }
    events?.notificationPermission(stage: 'soft_accepted', placement: placement);
    final granted = await osRequest();
    events?.notificationPermission(stage: granted ? 'os_granted' : 'os_denied', placement: placement);
    return granted;
  }

  /// GA4 user property `notif_permission`: `granted`, `denied` (asked and
  /// not allowed) or `unknown` (not allowed, never asked).
  Future<void> _reportPermissionState() async {
    final retention = _retention;
    if (retention == null) return;
    try {
      final enabled = await areNotificationsEnabled();
      final asked = (await SharedPreferences.getInstance()).getBool(_primerAskedKey) == true;
      retention.setNotificationPermission(permissionState(enabled: enabled, asked: asked));
    } on Object catch (e) {
      AppLog.warn('Could not read notification permission: $e');
    }
  }

  static String permissionState({required bool enabled, required bool asked}) =>
      enabled ? 'granted' : (asked ? 'denied' : 'unknown');

  // ------------------------------------------------- local daily reminder

  /// Schedules (or cancels) the 19:00 reminder for today's sheet, and the
  /// first-week comeback reminder ([ReminderPlan]).
  ///
  /// The device owns this reminder for every player, signed in or not: it
  /// works offline and needs no server. (It used to be skipped whenever the
  /// app had an API session, leaving it to a server push that never ran, so
  /// nobody who allowed notifications got one.) The server only sends what
  /// it alone knows: streak-at-risk, win-back and Pro coins.
  ///
  /// Called at launch, on pause and when settings or the daily change, so
  /// the comeback reminder is pushed back every time the player plays.
  ///
  /// [dailyOpened]: the player has looked at a daily sheet. The comeback
  /// reminder names [nextSheet], and the welcome gift when [giftAt] says it
  /// can be collected at that moment.
  Future<void> scheduleDailyReminder({
    required bool enabled,
    required bool todayDone,
    required bool dailyOpened,
    String? nextSheet,
    bool Function(DateTime at)? giftAt,
    String? localeCode,
  }) async {
    if (!_initialized) return;
    try {
      await _local.cancel(id: _reminderId);
      await _local.cancel(id: _comebackId);
      if (!enabled) return;
      final now = DateTime.now();
      final installedAt = InstallIdentity.current?.installedAt;
      final held = ReminderPlan.holdDaily(now: now, installedAt: installedAt, dailyOpened: dailyOpened);
      final fire = held ? null : ReminderPlan.dailyAt(now: now, todayDone: todayDone);
      // Null code = the device language (resolved to a shipped locale).
      final l = lookupAppLocalizations(resolveAppLocale(localeCode));
      if (fire != null) {
        await _local.zonedSchedule(
          id: _reminderId,
          title: l.reminderTitle,
          body: l.reminderBody,
          scheduledDate: tz.TZDateTime.from(fire, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({'type': 'daily_reminder', 'nav_route': '/daily', 'fire_at': fire.millisecondsSinceEpoch}),
        );
      }
      final comeback = ReminderPlan.comebackAt(
        now: now,
        installedAt: installedAt,
        enabled: enabled,
        permitted: await areNotificationsEnabled(),
        dailyAt: fire,
      );
      if (comeback != null) {
        await _local.zonedSchedule(
          id: _comebackId,
          title: nextSheet == null ? l.comebackReminderTitle : l.comebackReminderSheetTitle(nextSheet),
          body: giftAt?.call(comeback) ?? false
              ? l.comebackReminderGiftBody(WelcomeGift.coins)
              : l.comebackReminderBody,
          scheduledDate: tz.TZDateTime.from(comeback, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({
            'type': 'comeback_reminder',
            'nav_route': '/home',
            'fire_at': comeback.millisecondsSinceEpoch,
          }),
        );
      }
    } on Object catch (e) {
      AppLog.warn('Scheduling reminder failed: $e');
    }
  }

  /// Opens this app's system notification settings (Android).
  Future<void> openSystemSettings() async {
    try {
      await const MethodChannel('screw_out/notification_settings').invokeMethod<bool>('open');
    } on Object {
      // Not available on this platform.
    }
  }
}

/// FCM background messages: the notification block is shown by FCM itself.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

