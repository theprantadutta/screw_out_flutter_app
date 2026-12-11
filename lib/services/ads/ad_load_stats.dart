import '../analytics/retention_events.dart';

/// Ad load counters per format for one app session, sent as ONE GA4
/// `ad_load_stats` event per format when the app goes to the background,
/// then reset. Never one event per failure (retries alone would flood GA).
class AdLoadStats {
  final _byFormat = <String, _FormatStats>{};

  void requested(String format) => _of(format).requests++;

  void filled(String format) => _of(format).filled++;

  void failed(String format, int errorCode) {
    final s = _of(format);
    s.failed++;
    s.errors[errorCode] = (s.errors[errorCode] ?? 0) + 1;
  }

  _FormatStats _of(String format) => _byFormat.putIfAbsent(format, _FormatStats.new);

  /// Sends one event per format that made a request since the last flush,
  /// then starts counting afresh. Nothing to send: nothing is sent.
  void flush(RetentionEvents events) {
    for (final MapEntry(key: format, value: s) in _byFormat.entries) {
      if (s.requests == 0 && s.filled == 0 && s.failed == 0) continue;
      int? top;
      var topCount = 0;
      s.errors.forEach((code, count) {
        if (count > topCount) {
          top = code;
          topCount = count;
        }
      });
      events.adLoadStats(
        format: format,
        requests: s.requests,
        filled: s.filled,
        failed: s.failed,
        topErrorCode: top,
      );
    }
    _byFormat.clear();
  }
}

class _FormatStats {
  int requests = 0;
  int filled = 0;
  int failed = 0;
  final errors = <int, int>{};
}
