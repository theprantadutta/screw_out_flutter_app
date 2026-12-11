import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/services/update/app_version.dart';

/// The same vectors drive the API's C# AppVersion tests
/// (tests/ScrewOut.Application.Tests/AppReleases/app_version_vectors.json):
/// the dashboard validates a minimum with the server's parser and the app
/// compares itself with this one, so they must agree exactly.
void main() {
  final vectors =
      jsonDecode(File('test/services/update/app_version_vectors.json').readAsStringSync()) as Map<String, dynamic>;

  test('accepts every valid vector', () {
    for (final raw in vectors['valid'] as List) {
      expect(AppVersion.tryParse(raw as String), isNotNull, reason: raw);
    }
  });

  test('rejects every invalid vector', () {
    for (final raw in vectors['invalid'] as List) {
      expect(AppVersion.tryParse(raw as String?), isNull, reason: '$raw');
    }
  });

  test('orders by segment value, both ways', () {
    for (final pair in vectors['ordered'] as List) {
      final [higher, lower] = (pair as List).cast<String>();
      final h = AppVersion.tryParse(higher)!, l = AppVersion.tryParse(lower)!;
      expect(h.compareTo(l), greaterThan(0), reason: '$higher > $lower');
      expect(l.compareTo(h), lessThan(0), reason: '$lower < $higher');
      expect(l < h, isTrue);
      expect(h < l, isFalse);
    }
  });

  test('a missing segment reads as 0', () {
    for (final pair in vectors['equal'] as List) {
      final [a, b] = (pair as List).cast<String>();
      final va = AppVersion.tryParse(a)!, vb = AppVersion.tryParse(b)!;
      expect(va.compareTo(vb), 0, reason: '$a == $b');
      expect(va, vb);
      expect(va.hashCode, vb.hashCode);
    }
  });
}
