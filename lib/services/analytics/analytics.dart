import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/widgets.dart';

import '../app_log.dart';
import '../ports.dart';

/// One analytics destination.
abstract interface class AnalyticsClient {
  void track(String event, Map<String, Object?> params);
  void screen(String name);
}

/// A destination that also keeps user properties (Firebase, the debug
/// console). Backend telemetry has none, so it is a separate interface.
abstract interface class UserPropertyClient {
  void setUserProperty(String name, String? value);
}

/// Fan-out to every client (snake-classic's AnalyticsFacade). A failing
/// client never breaks the others or the caller.
class AnalyticsFacade implements AnalyticsPort {
  AnalyticsFacade(this._clients);

  final List<AnalyticsClient> _clients;

  @override
  void track(String event, [Map<String, Object?> params = const {}]) {
    for (final c in _clients) {
      try {
        c.track(event, params);
      } on Object catch (e) {
        AppLog.warn('analytics client failed on $event: $e');
      }
    }
  }

  @override
  void screen(String name) {
    for (final c in _clients) {
      try {
        c.screen(name);
      } on Object {
        // ignore
      }
    }
  }

  @override
  void setUserProperty(String name, String? value) {
    for (final c in _clients) {
      if (c is! UserPropertyClient) continue;
      final client = c as UserPropertyClient;
      try {
        client.setUserProperty(name, value);
      } on Object catch (e) {
        AppLog.warn('analytics client failed on user property $name: $e');
      }
    }
  }
}

/// The platform analytics destination for this run: the console in debug,
/// Firebase in release, and nothing on a Firebase Test Lab / Play
/// pre-launch robot (it must never count as a player) or when Firebase is
/// unavailable. Backend telemetry is added separately.
List<AnalyticsClient> platformAnalyticsClients({
  required bool debug,
  required bool firebase,
  required bool testLab,
  AnalyticsClient Function()? firebaseClient,
}) => [
  if (debug)
    DebugAnalyticsClient()
  else if (firebase && !testLab)
    (firebaseClient ?? FirebaseAnalyticsClient.new)(),
];

/// Firebase Analytics (release builds). Params are coerced to the types
/// GA4 accepts; nothing personal is ever sent.
class FirebaseAnalyticsClient implements AnalyticsClient, UserPropertyClient {
  FirebaseAnalyticsClient([FirebaseAnalytics? analytics]) : _fa = analytics ?? FirebaseAnalytics.instance;

  final FirebaseAnalytics _fa;

  @override
  void track(String event, Map<String, Object?> params) {
    final clean = <String, Object>{};
    params.forEach((k, v) {
      if (v is num || v is String) {
        clean[k] = v!;
      } else if (v is bool) {
        clean[k] = v ? 1 : 0;
      }
    });
    _fa.logEvent(name: event, parameters: clean);
  }

  @override
  void screen(String name) => _fa.logScreenView(screenName: name);

  @override
  void setUserProperty(String name, String? value) => _fa.setUserProperty(name: name, value: value);
}

/// Debug builds: log to the console instead.
class DebugAnalyticsClient implements AnalyticsClient, UserPropertyClient {
  @override
  void track(String event, Map<String, Object?> params) => AppLog.info('analytics: $event $params');

  @override
  void screen(String name) => AppLog.info('analytics: screen $name');

  @override
  void setUserProperty(String name, String? value) => AppLog.info('analytics: user property $name=$value');
}

/// Screen views from route names (every GoRoute carries a `name`).
class AnalyticsRouteObserver extends NavigatorObserver {
  AnalyticsRouteObserver(this._analytics);

  final AnalyticsPort _analytics;

  void _report(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name != null && name.isNotEmpty) _analytics.screen(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _report(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _report(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _report(previousRoute);
}
