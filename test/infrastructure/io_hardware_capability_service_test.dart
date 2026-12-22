import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/hardware/domain/services/hardware_capability_policy.dart';
import 'package:open_mux/features/hardware/data/hardware_capability_factory.dart';
import 'package:open_mux/features/hardware/data/io_hardware_capability_service.dart';

/// Estas pruebas solo se ejecutan en la VM (no en Web) y validan el adaptador
/// IO real del anfitrión: `dart:io`, `dart:ffi` y `system_info2`.
void main() {
  test('createHardwareCapabilityService devuelve el adaptador IO en la VM', () {
    expect(
      createHardwareCapabilityService(),
      isA<IoHardwareCapabilityService>(),
    );
  });

  test('analyze lee CPU/SO reales y clasifica de forma coherente', () async {
    const service = IoHardwareCapabilityService();
    final profile = await service.analyze();

    expect(profile.platformKind, isNot(HardwarePlatformKind.web));
    expect(profile.isWeb, isFalse);
    if (Platform.isAndroid || Platform.isIOS) {
      expect(profile.platformKind, HardwarePlatformKind.mobile);
    } else {
      expect(profile.platformKind, HardwarePlatformKind.desktop);
    }
    expect(profile.operatingSystem, Platform.operatingSystem);
    expect(profile.architecture, isNotNull);
    expect(profile.architecture, isNotEmpty);
    expect(profile.cpuCores, greaterThanOrEqualTo(1));
    expect(profile.cpuCores, Platform.numberOfProcessors);

    if (profile.totalMemoryMb != null) {
      expect(profile.totalMemoryMb, greaterThan(0));
    }
    if (profile.availableMemoryMb != null) {
      expect(profile.availableMemoryMb, greaterThanOrEqualTo(0));
      if (profile.totalMemoryMb != null) {
        expect(
          profile.availableMemoryMb,
          lessThanOrEqualTo(profile.totalMemoryMb!),
        );
      }
    }

    // El nivel debe coincidir exactamente con la política aplicada a los datos
    // que el adaptador expuso.
    expect(
      profile.level,
      HardwareCapabilityPolicy.classifyIo(
        cpuCores: profile.cpuCores,
        totalMemoryMb: profile.totalMemoryMb,
        availableMemoryMb: profile.availableMemoryMb,
      ),
    );
    expect(profile.notes, isNotEmpty);
    expect(profile.mediaCapabilities, isEmpty);
  });
}
