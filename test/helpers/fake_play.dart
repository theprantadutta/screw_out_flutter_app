import 'dart:async';

import 'package:in_app_update/in_app_update.dart';
import 'package:screw_out/services/update/in_app_update_service.dart';

/// Play's update answer, for tests.
AppUpdateInfo info({
  bool available = true,
  int priority = 0,
  bool immediate = true,
  bool flexible = true,
  InstallStatus status = InstallStatus.unknown,
}) => AppUpdateInfo(
  updateAvailability: available ? UpdateAvailability.updateAvailable : UpdateAvailability.updateNotAvailable,
  immediateUpdateAllowed: immediate,
  immediateAllowedPreconditions: null,
  flexibleUpdateAllowed: flexible,
  flexibleAllowedPreconditions: null,
  availableVersionCode: 2,
  installStatus: status,
  packageName: 'com.pranta.screwout',
  clientVersionStalenessDays: null,
  updatePriority: priority,
);

/// Play's in-app update calls without the plugin.
class FakePlay extends PlayUpdateApi {
  FakePlay(this.answer);

  Future<AppUpdateInfo> Function() answer;
  AppUpdateResult immediateResult = AppUpdateResult.success;
  int checks = 0, immediates = 0, flexibles = 0, completes = 0;
  final installs = StreamController<InstallStatus>.broadcast();

  @override
  Future<AppUpdateInfo> checkForUpdate() {
    checks++;
    return answer();
  }

  @override
  Future<AppUpdateResult> performImmediateUpdate() async {
    immediates++;
    return immediateResult;
  }

  @override
  Future<AppUpdateResult> startFlexibleUpdate() async {
    flexibles++;
    return AppUpdateResult.success;
  }

  @override
  Future<void> completeFlexibleUpdate() async => completes++;

  @override
  Stream<InstallStatus> get installUpdateListener => installs.stream;
}
