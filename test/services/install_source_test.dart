import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw_out/services/install_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('screw_out/install_source_under_test');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void answer(Object? Function(MethodCall call) reply) =>
      messenger.setMockMethodCallHandler(channel, (call) async => reply(call));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<String> read(TargetPlatform platform) => InstallSource.read(channel: channel, platform: platform);

  test('both native sides register the channel Dart asks', () {
    final name = '"${InstallSource.defaultChannel.name}"';
    expect(
      File('android/app/src/main/kotlin/com/pranta/screwout/MainActivity.kt').readAsStringSync(),
      contains(name),
    );
    expect(File('ios/Runner/AppDelegate.swift').readAsStringSync(), contains(name));
  });

  group('Android installers', () {
    test('Play', () {
      expect(
        InstallSource.fromAndroid(installer: 'com.android.vending', initiator: 'com.android.vending', packageSource: 2),
        'play',
      );
      // Android 10 and older only know the installer.
      expect(InstallSource.fromAndroid(installer: 'com.android.vending'), 'play');
    });

    test('other stores, known by name or by their own claim', () {
      expect(InstallSource.fromAndroid(installer: 'com.sec.android.app.samsungapps'), 'other_store');
      expect(InstallSource.fromAndroid(installer: 'com.example.new.store', packageSource: 2), 'other_store');
    });

    test('sideloads: adb, an APK opened by hand, a file app', () {
      expect(InstallSource.fromAndroid(), 'sideload');
      expect(InstallSource.fromAndroid(installer: ''), 'sideload');
      expect(InstallSource.fromAndroid(installer: 'com.google.android.packageinstaller'), 'sideload');
      expect(InstallSource.fromAndroid(installer: 'com.example.files', packageSource: 3), 'sideload');
      expect(InstallSource.fromAndroid(installer: 'com.example.browser', packageSource: 4), 'sideload');
    });

    test('adb cannot pass as Play by naming it as the installer', () {
      expect(
        InstallSource.fromAndroid(installer: 'com.android.vending', initiator: 'com.android.shell'),
        'sideload',
      );
    });

    test('an installer nobody knows is unknown', () {
      expect(InstallSource.fromAndroid(installer: 'com.example.cloner'), 'unknown');
      expect(InstallSource.fromAndroid(installer: 'com.example.cloner', packageSource: 1), 'unknown');
    });
  });

  group('read', () {
    test('Android: maps what MainActivity reports', () async {
      answer((call) => call.method == 'installSource'
          ? {'installer': 'com.android.vending', 'initiator': 'com.android.vending', 'package_source': null}
          : null);
      expect(await read(TargetPlatform.android), 'play');
    });

    test('iOS: passes the known values, anything else is unknown', () async {
      for (final (reply, expected) in [
        ('app_store', 'app_store'),
        ('testflight', 'testflight'),
        ('unknown', 'unknown'),
        ('surprise', 'unknown'),
        (null, 'unknown'),
      ]) {
        answer((_) => reply);
        expect(await read(TargetPlatform.iOS), expected);
      }
    });

    test('an error, a missing handler or another platform is unknown, never a throw', () async {
      answer((_) => throw PlatformException(code: 'boom'));
      expect(await read(TargetPlatform.android), 'unknown');
      expect(await read(TargetPlatform.iOS), 'unknown');

      messenger.setMockMethodCallHandler(channel, null);
      expect(await read(TargetPlatform.android), 'unknown');
      expect(await read(TargetPlatform.windows), 'unknown');
    });
  });
}
