/// A dotted-numeric version ("1.4.2"), ordered segment by segment.
///
/// Mirrors `AppVersion` in the API (Features/AppReleases/Commands/
/// AppVersion.cs), which validates what the operator types on the
/// dashboard. The two must agree about parsing and ordering, or the server
/// would accept a minimum the client reads differently. Both are checked
/// against the same vectors: test/services/update/app_version_vectors.json
/// here and tests/.../AppReleases/app_version_vectors.json in the API.
///
/// Rules: 1 to 4 segments, each 1 to 6 ASCII digits, surrounding
/// whitespace trimmed, nothing else (no "v", no "-beta", no "+build"). A
/// missing segment reads as 0, so 1.4 and 1.4.0 are the same version.
class AppVersion implements Comparable<AppVersion> {
  const AppVersion._(this.segments);

  final List<int> segments;

  static final RegExp _shape = RegExp(r'^[0-9]{1,6}(\.[0-9]{1,6}){0,3}$');

  /// Null rather than throwing: every caller treats an unreadable version
  /// as "do nothing", and that must not be an exception path.
  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (!_shape.hasMatch(trimmed)) return null;
    return AppVersion._(trimmed.split('.').map(int.parse).toList(growable: false));
  }

  @override
  int compareTo(AppVersion other) {
    final length = segments.length > other.segments.length ? segments.length : other.segments.length;
    for (var i = 0; i < length; i++) {
      final a = i < segments.length ? segments[i] : 0;
      final b = i < other.segments.length ? other.segments[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    return 0;
  }

  bool operator <(AppVersion other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) => other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode {
    // Trailing zeros don't change the version, so they can't change the hash.
    var end = segments.length;
    while (end > 0 && segments[end - 1] == 0) {
      end--;
    }
    return Object.hashAll(segments.take(end));
  }

  @override
  String toString() => segments.join('.');
}
