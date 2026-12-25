import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:go_router/go_router.dart';

import 'app.dart';
import 'core/di/injection.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/install_identity.dart';
import 'core/theme/blueprint_tokens.dart';
import 'data/database/app_database.dart';
import 'firebase_options.dart';
import 'game/generator/curriculum.dart' show codeFor;
import 'game/generator/daily.dart';
import 'l10n/app_locales.dart';
import 'l10n/app_localizations.dart';
import 'presentation/bloc/display/display_cubit.dart';
import 'presentation/bloc/auth/auth_cubit.dart';
import 'presentation/bloc/premium/premium_cubit.dart';
import 'presentation/bloc/progress/progress_cubit.dart';
import 'presentation/bloc/settings/settings_cubit.dart';
import 'router/app_router.dart';
import 'router/routes.dart';
import 'screens/licenses/licenses_screen.dart';
import 'services/audio/audio_service.dart';
import 'services/badge_watcher.dart';
import 'services/ads/ad_service.dart';
import 'services/analytics/analytics.dart';
import 'services/analytics/player_journey.dart';
import 'services/analytics/retention_events.dart';
import 'services/analytics/telemetry.dart';
import 'services/app_log.dart';
import 'services/daily_invite.dart';
import 'services/install_source.dart';
import 'services/level_pack_service.dart';
import 'services/level_repository.dart';
import 'services/notifications/notification_service.dart';
import 'services/ports.dart';
import 'services/progress_service.dart';
import 'services/purchases/purchase_service.dart';
import 'services/sync/sync_engine.dart';
import 'services/test_lab_detector.dart';
import 'services/user_service.dart';
import 'services/update/update_prompts.dart';
import 'services/welcome_gift.dart';
import 'widgets/bp/bp_buttons.dart';
import 'widgets/bp/bp_screen.dart';
import 'widgets/sync_notices.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  try {
    final (:firebase, :testLab, :installSource) = await _preBoot();
    configureDependencies(
      firebase: firebase,
      testLab: testLab,
      installSource: installSource,
      journey: await _loadJourney(),
    );
    // Before any event of our own, so every one of them carries it.
    RetentionEvents.of(getIt<AnalyticsPort>()).setInstallSource(installSource);
    final ready = _bootstrapServices(firebase: firebase);
    final router = createAppRouter(
      ready: ready,
      observers: [AnalyticsRouteObserver(getIt<AnalyticsPort>())],
      packs: getIt<LevelPackService>(),
    );
    _wireRouter(router, ready);
    _AppLifecycle(firebase: firebase).attach();
    runApp(ScrewOutApp(router: router));
  } on Object catch (e, s) {
    AppLog.error('Startup failed', e, s);
    runApp(_StartupFailureApp(error: e));
  } finally {
    binding.addPostFrameCallback((_) {
      FlutterNativeSplash.remove();
      // The refresh-rate plugin needs an attached view.
      if (getIt.isRegistered<DisplayCubit>()) unawaited(getIt<DisplayCubit>().initialize());
    });
  }
}

/// Everything that must exist before the first frame. Returns whether
/// Firebase is available, whether this is a Firebase Test Lab / Play
/// pre-launch robot (analytics, crash reports and ads stay off there) and
/// where the app was installed from (a tag on the numbers, nothing else).
Future<({bool firebase, bool testLab, String installSource})> _preBoot() async {
  // Asked first, so Analytics can be switched off right after Firebase
  // starts and before the app logs any event of its own.
  final testLab = await TestLabDetector().isTestLab();
  final installSource = await InstallSource.read();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  try {
    await dotenv.load(fileName: '.env');
  } on Object catch (e) {
    AppLog.warn('.env missing - using production defaults: $e');
  }
  var firebase = false;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (testLab) await _silenceAnalytics();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    firebase = true;
    await _setUpCrashlytics(testLab: testLab, installSource: installSource);
  } on Object catch (e) {
    AppLog.warn('Firebase unavailable - accounts, push and analytics off: $e');
  }
  registerFontLicenses();
  await InstallIdentity.load();
  return (firebase: firebase, testLab: testLab, installSource: installSource);
}

/// Device-only GA4 retention state (sheet count, open sheet); in memory
/// when storage is unavailable.
Future<PlayerJourney> _loadJourney() async {
  try {
    return await PlayerJourney.load();
  } on Object catch (e) {
    AppLog.warn('PlayerJourney storage unavailable: $e');
    return PlayerJourney.memory();
  }
}

/// Test Lab robots must not count as players: stops Firebase Analytics
/// collection on this device (the SDK persists the choice). The app's own
/// events are also never routed to Firebase there (see injection.dart).
Future<void> _silenceAnalytics() async {
  try {
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
  } on Object catch (e) {
    AppLog.warn('Could not disable Analytics on a Test Lab device: $e');
  }
}

/// Crash reporting (Firebase Crashlytics), release builds only: debug runs
/// keep Flutter's own console errors and never pollute the dashboard.
/// Uncaught Flutter and platform errors are reported as crashes; handled
/// ones logged through [AppLog.error] as non-fatal issues. Nothing personal
/// is attached (no user id, no emails): stack traces, device and version.
/// Off on Test Lab / Play pre-launch robots, whose crashes are already in
/// the pre-launch report and would only skew the real crash-free rate.
///
/// On Android the manifest starts collection off, and this call is what turns
/// it on (it wins over the manifest and persists). Until the game has been
/// opened once, a crash stays on the device: scanners that open only a
/// library activity never report. It is sent if the game is opened later.
Future<void> _setUpCrashlytics({required bool testLab, required String installSource}) async {
  final crashlytics = FirebaseCrashlytics.instance;
  final enabled = !kDebugMode && !testLab;
  await crashlytics.setCrashlyticsCollectionEnabled(enabled);
  if (!enabled) return;
  unawaited(
    crashlytics
        .setCustomKey('install_source', installSource)
        .catchError((Object e) => AppLog.warn('Crashlytics install_source key failed: $e')),
  );
  FlutterError.onError = crashlytics.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(crashlytics.recordError(error, stack, fatal: true));
    return true;
  };
  AppLog.onError = (message, error, stack) =>
      unawaited(crashlytics.recordError(error ?? message, stack, reason: message));
}

/// Async start-up the splash waits on. Local state (levels, settings,
/// progress) always finishes first - routing depends on it - and only the
/// rest gets the 25 s budget (like snake-classic).
Future<void> _bootstrapServices({required bool firebase}) async {
  final db = getIt<AppDatabase>();
  await db.initializeDefaults();
  await getIt<LevelRepository>().load();

  final settings = getIt<SettingsCubit>();
  final osReducedMotion = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
  await settings.load(osReducedMotion: osReducedMotion);
  await getIt<ProgressCubit>().initialize();
  await getIt<PremiumCubit>().initialize();
  await _reportRetentionLaunch();

  Future<void> run() async {
    await getIt<ConnectivityService>().initialize();

    // Music is on by default since the "Workshop" loop exists; installs that
    // saved the old off-by-default once get it switched on, one time only.
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('music_default_on_v1') ?? false)) {
      if (!settings.state.music) await settings.setMusic(true);
      await prefs.setBool('music_default_on_v1', true);
    }
    unawaited(getIt<AudioService>().initialize());

    // UI tick: sound + selection haptic on every Blueprint button.
    final sound = getIt<SoundPort>();
    bpUiTick = () {
      if (settings.state.sound) sound.play(Sfx.tick);
      if (settings.state.haptics) HapticFeedback.selectionClick();
    };
    bpUiToggle = () {
      if (settings.state.sound) sound.play(Sfx.toggle);
      if (settings.state.haptics) HapticFeedback.selectionClick();
    };

    final user = getIt<UserService>();
    final purchases = getIt<PurchaseService>();
    final notifications = getIt<NotificationService>();
    final packs = getIt<LevelPackService>();
    user.onSession.addAll([
      purchases.onSession,
      notifications.registerToken,
      () => packs.refresh(force: true),
    ]);
    user.onSignedOut.add(() => getIt<PremiumCubit>().apply(isPro: false, adsRemoved: false));

    getIt<SyncEngine>().start();
    getIt<TelemetryUploader>().start();
    if (firebase) {
      await getIt<AuthCubit>().initialize();
    }
    // Store, ads and push never block the first screen.
    unawaited(purchases.initialize());
    // Size the banner slot first (fast), so Home never shifts when it loads.
    await getIt<AdService>().prepareBanner().timeout(const Duration(seconds: 2), onTimeout: () {});
    unawaited(getIt<AdService>().initialize());
    if (firebase) {
      unawaited(notifications.initialize().then((_) => notifications.registerToken()));
    }
    unawaited(packs.prefetchIfNear(getIt<ProgressCubit>().state.currentLevel));
    unawaited(_scheduleReminder());
  }

  await run().timeout(
    const Duration(seconds: 25),
    onTimeout: () => AppLog.warn('Bootstrap exceeded 25 s - continuing with what is ready'),
  );
}

/// GA4 retention bookkeeping at launch, before any sheet can open: seeds the
/// sheet count from local progress, reports a sheet the OS killed last
/// time, and sets the install-week and onboarding user properties.
Future<void> _reportRetentionLaunch() async {
  try {
    final clears = (await getIt<ProgressService>().snapshot()).clears.values;
    DateTime? first;
    for (final c in clears) {
      if (first == null || c.firstClearedAt.isBefore(first)) first = c.firstClearedAt;
    }
    reportRetentionLaunch(
      journey: getIt<PlayerJourney>(),
      events: RetentionEvents.of(getIt<AnalyticsPort>()),
      installedAt: InstallIdentity.current?.installedAt ?? DateTime.now(),
      sheetsCleared: clears.length,
      firstClearAt: first,
    );
  } on Object catch (e) {
    AppLog.warn('Retention launch analytics failed: $e');
  }
}

/// Deep links, the notification soft-ask and reminder rescheduling.
void _wireRouter(GoRouter router, Future<void> ready) {
  final notifications = getIt<NotificationService>()..navigate = router.go;
  unawaited(
    ready.then((_) {
      notifications.markAppReady();
      _PrimerTrigger(router, notifications).attach();
      _AccountNotices().attach();
      // Update prompts (Play in-app updates on Android, the dashboard's
      // release row on both): once per launch, on Home only.
      getIt<UpdatePrompts>().attach(
        path: () => router.routerDelegate.currentConfiguration.uri.path,
        routes: router.routerDelegate,
        context: () => rootNavigatorKey.currentContext,
      );
      void noteDaily() {
        final path = router.routerDelegate.currentConfiguration.uri.path;
        if (path.startsWith(AppRoutes.daily)) unawaited(DailyInvite.markOpened());
      }

      router.routerDelegate.addListener(noteDaily);
      noteDaily();
      getIt<SettingsCubit>().stream.listen((_) => unawaited(_scheduleReminder()));
      getIt<ProgressCubit>().stream
          .map((p) => p.dailyDone.length)
          .distinct()
          .listen((_) => unawaited(_scheduleReminder()));
    }),
  );
}

Future<void> _scheduleReminder() async {
  final settings = getIt<SettingsCubit>().state;
  final progress = getIt<ProgressCubit>().state;
  final done = progress.dailyDone.contains(DailySheets.dateKey(DateTime.now()));
  final next = progress.currentLevel;
  await getIt<NotificationService>().scheduleDailyReminder(
    enabled: settings.dailyReminder,
    todayDone: done,
    dailyOpened: progress.dailyDone.isNotEmpty || await DailyInvite.everOpened(),
    nextSheet: next <= getIt<LevelRepository>().totalLevels ? codeFor(next) : null,
    giftAt: (at) => WelcomeGift.readyAt(progress, at),
    localeCode: settings.localeCode,
  );
}

/// Shows the notification soft-ask once, after the 3rd cleared sheet, the
/// next time the player is on a menu screen (never mid-level). The fallback
/// for players the result card did not ask (see GiftPromise).
class _PrimerTrigger {
  _PrimerTrigger(this._router, this._notifications);

  final GoRouter _router;
  final NotificationService _notifications;
  bool _done = false;
  bool _waitingForUpdates = false;

  void attach() => _router.routerDelegate.addListener(_check);

  void _check() {
    if (_done) return;
    final cleared = getIt<ProgressCubit>().state.totalCleared;
    if (cleared < 3) return;
    final path = _router.routerDelegate.currentConfiguration.uri.path;
    if (path.startsWith('/play') || path.startsWith('/daily/play') || path == '/') return;
    // Update prompts go first. One that showed is this visit's
    // interruption, so the soft-ask waits for the next navigation; a
    // blocked build gets nothing else at all.
    final updates = getIt<UpdatePrompts>();
    if (updates.blocking) return;
    if (!updates.isSettled) {
      if (!_waitingForUpdates) {
        _waitingForUpdates = true;
        unawaited(
          updates.settled.then((shown) {
            _waitingForUpdates = false;
            if (!shown) _check();
          }),
        );
      }
      return;
    }
    _done = true;
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      final context = rootNavigatorKey.currentContext;
      if (context != null && context.mounted) {
        unawaited(_notifications.maybeShowPrimer(context, clearedSheets: cleared));
      }
    });
  }
}

/// App-wide account notices nobody tapped for: another device's progress
/// arriving, a delayed restore, Pro switching on. Queued so a sign-in
/// toast and the Pro toast both get read.
class _AccountNotices {
  bool? _wasPro;

  void attach() {
    // Workshop record: toast a badge the moment it is earned in play.
    final progress = getIt<ProgressCubit>();
    unawaited(
      BadgeWatcher(progress.stream, (badge) {
        final target = _target();
        if (target == null) return;
        showBpToastOn(target.$1, target.$2.badgeEarnedToast(badge.title(target.$2)), kind: BpToastKind.success, queue: true);
      }).start(progress.state),
    );
    getIt<SyncEngine>().reports.listen((report) {
      final target = _target();
      if (target == null) return;
      final auth = getIt<AuthCubit>().state;
      final (msg, kind) = syncNotice(target.$2, report, name: auth.displayName ?? auth.username ?? '');
      showBpToastOn(target.$1, msg, kind: kind, queue: true);
    });
    final premium = getIt<PremiumCubit>();
    _wasPro = premium.state.isPro;
    premium.stream.listen((s) {
      final was = _wasPro;
      _wasPro = s.isPro;
      // Only a real switch-on (sign-in, grant, purchase restore) - never the
      // cached state loading at launch.
      if (was != false || !s.isPro) return;
      final target = _target();
      if (target == null) return;
      showBpToastOn(target.$1, target.$2.proActivated, kind: BpToastKind.success, queue: true);
    });
  }

  /// The root navigator's overlay (the navigator's own context sits above
  /// it, so a context lookup would find nothing) and the app's strings.
  (OverlayState, AppLocalizations)? _target() {
    final nav = rootNavigatorKey.currentState;
    final context = rootNavigatorKey.currentContext;
    final overlay = nav?.overlay;
    if (overlay == null || context == null || !context.mounted) return null;
    final l = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return l == null ? null : (overlay, l);
  }
}

/// Resume / pause wiring (snake-classic's lifecycle observer).
class _AppLifecycle with WidgetsBindingObserver {
  _AppLifecycle({required this.firebase});

  final bool firebase;

  void attach() => WidgetsBinding.instance.addObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_onResume());
      case AppLifecycleState.paused:
        unawaited(_onPause());
      default:
        break;
    }
  }

  Future<void> _onResume() async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Android drops the window's preferred display mode in the background.
    unawaited(getIt<DisplayCubit>().apply());
    getIt<TelemetryRecorder>().onForeground();
    // Pull what the account's other devices did while this one was away.
    if (firebase) {
      unawaited(getIt<UserService>().ensureBackendSession().then((_) => getIt<SyncEngine>().refresh()));
    }
    getIt<SyncEngine>().schedule(immediate: true);
    unawaited(getIt<PurchaseService>().onResume());
    unawaited(getIt<AdService>().onResumed());
    unawaited(getIt<LevelPackService>().prefetchIfNear(getIt<ProgressCubit>().state.currentLevel));
  }

  Future<void> _onPause() async {
    getIt<TelemetryRecorder>().onBackground();
    getIt<AdService>().onBackgrounded();
    unawaited(getIt<SyncEngine>().syncNow());
    unawaited(getIt<TelemetryUploader>().upload());
    unawaited(_scheduleReminder());
  }
}

/// Dependency-free recovery screen when start-up itself fails.
class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    supportedLocales: AppLocalizations.supportedLocales,
    localeListResolutionCallback: appLocaleResolution,
    home: Scaffold(
      backgroundColor: BpColor.sheet,
      body: Builder(
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(BpSpace.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Screw Out.', textDirection: TextDirection.ltr, style: BpType.screenTitle.copyWith(color: BpColor.line)),
                const SizedBox(height: BpSpace.s4),
                Text(
                  AppLocalizations.of(context).startupFailed,
                  style: BpType.label.copyWith(color: BpColor.textSecondary),
                ),
                if (kDebugMode) ...[
                  const SizedBox(height: BpSpace.s4),
                  Text('$error', style: BpType.caption.copyWith(color: BpColor.blocked)),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
