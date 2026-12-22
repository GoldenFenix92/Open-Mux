import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:isolate';

import 'package:system_info2/system_info2.dart';

import '../../domain/entities/hardware_profile.dart';
import '../../domain/services/hardware_capability_policy.dart';
import '../../domain/services/hardware_capability_service.dart';

/// Adaptador de escritorio y móvil de [HardwareCapabilityService].
///
/// Usa `dart:io` para CPU/plataforma y `system_info2` para memoria física.
/// Las sondas de memoria se ejecutan en un isolate para no bloquear la UI y
/// cada lectura está protegida: si el sistema no expone un dato, se devuelve
/// `null` y la clasificación sigue siendo conservadora.
class IoHardwareCapabilityService implements HardwareCapabilityService {
  const IoHardwareCapabilityService();

  @override
  Future<HardwareProfile> analyze() async {
    final os = Platform.operatingSystem;
    final isMobile = Platform.isAndroid || Platform.isIOS;
    final platformKind =
        isMobile ? HardwarePlatformKind.mobile : HardwarePlatformKind.desktop;

    final reportedCores = Platform.numberOfProcessors;
    final cores = reportedCores < 1 ? 1 : reportedCores;

    (int? totalMb, int? availableMb) memory;
    try {
      memory = await Isolate.run(_probeMemory);
    } catch (_) {
      memory = (null, null);
    }

    var totalMemoryMb = memory.$1;
    var availableMemoryMb = memory.$2;
    if (totalMemoryMb != null && totalMemoryMb <= 0) totalMemoryMb = null;
    if (availableMemoryMb != null && availableMemoryMb < 0) {
      availableMemoryMb = null;
    }
    if (totalMemoryMb != null &&
        availableMemoryMb != null &&
        availableMemoryMb > totalMemoryMb) {
      availableMemoryMb = totalMemoryMb;
    }

    final level = HardwareCapabilityPolicy.classifyIo(
      cpuCores: cores,
      totalMemoryMb: totalMemoryMb,
      availableMemoryMb: availableMemoryMb,
    );

    final architecture = Abi.current().toString().replaceFirst('Abi.', '');

    final notes = <String>[
      if (totalMemoryMb == null)
        'No se pudo leer la memoria física total en este sistema; la clasificación se basa solo en núcleos de CPU y es conservadora.'
      else if (availableMemoryMb == null)
        'La memoria disponible no está expuesta por el sistema; se usó la memoria total para clasificar.'
      else if (availableMemoryMb < HardwareCapabilityPolicy.lowAvailableMemoryMb)
        'La memoria disponible es inferior a 1 GB; se degradó un nivel de capacidad por seguridad.',
      if (isMobile)
        'En dispositivos móviles el rendimiento sostenido también depende de la batería y la temperatura.',
      'Los datos de memoria pueden variar mientras se ejecutan otras aplicaciones.',
    ];

    return HardwareProfile(
      platformKind: platformKind,
      level: level,
      cpuCores: cores,
      totalMemoryMb: totalMemoryMb,
      availableMemoryMb: availableMemoryMb,
      operatingSystem: os,
      architecture: architecture,
      notes: List.unmodifiable(notes),
    );
  }
}

/// Sonda ejecutada en un isolate: devuelve (RAM total MiB, RAM disponible MiB).
(int?, int?) _probeMemory() {
  int? totalMb;
  int? availableMb;

  try {
    totalMb = (SysInfo.getTotalPhysicalMemory() / (1024 * 1024)).round();
  } catch (_) {
    totalMb = null;
  }

  try {
    availableMb =
        (SysInfo.getAvailablePhysicalMemory() / (1024 * 1024)).round();
  } catch (_) {
    availableMb = null;
  }

  return (totalMb, availableMb);
}
