import '../entities/hardware_profile.dart';

/// Reglas neutrales y deterministas para clasificar un perfil de hardware.
abstract final class HardwareCapabilityPolicy {
  /// Umbrales de escritorio/móvil (núcleos lógicos y RAM total en MiB).
  static const int extremeMinCores = 16;
  static const int extremeMinMemoryMb = 32768;
  static const int highMinCores = 8;
  static const int highMinMemoryMb = 16384;
  static const int mediumMinCores = 4;
  static const int mediumMinMemoryMb = 8192;

  /// Si la RAM disponible cae por debajo de este valor, se degrada un nivel.
  static const int lowAvailableMemoryMb = 1024;

  /// Capacidad para escritorio y móvil usando CPU y memoria del sistema.
  ///
  /// Si la memoria total no es accesible, se aplica una estimación conservadora
  /// basada solo en núcleos y nunca se concede el nivel [extreme].
  static HardwareCapabilityLevel classifyIo({
    required int cpuCores,
    int? totalMemoryMb,
    int? availableMemoryMb,
  }) {
    final cores = cpuCores < 1 ? 1 : cpuCores;
    HardwareCapabilityLevel level;

    if (totalMemoryMb == null) {
      if (cores >= extremeMinCores) {
        level = HardwareCapabilityLevel.high;
      } else if (cores >= highMinCores) {
        level = HardwareCapabilityLevel.medium;
      } else {
        level = HardwareCapabilityLevel.low;
      }
    } else if (cores >= extremeMinCores &&
        totalMemoryMb >= extremeMinMemoryMb) {
      level = HardwareCapabilityLevel.extreme;
    } else if (cores >= highMinCores && totalMemoryMb >= highMinMemoryMb) {
      level = HardwareCapabilityLevel.high;
    } else if (cores >= mediumMinCores && totalMemoryMb >= mediumMinMemoryMb) {
      level = HardwareCapabilityLevel.medium;
    } else {
      level = HardwareCapabilityLevel.low;
    }

    if (totalMemoryMb != null &&
        availableMemoryMb != null &&
        availableMemoryMb < lowAvailableMemoryMb) {
      level = level.downgraded;
    }
    return level;
  }

  /// Ajusta el nivel si la sonda real de códecs no encontró ningún códec de
  /// video: sin decodificación local el entorno se considera conservador.
  static HardwareCapabilityLevel adjustForCodecs({
    required HardwareCapabilityLevel level,
    required bool codecsProbed,
    required List<String> supportedVideoCodecs,
  }) {
    if (codecsProbed && supportedVideoCodecs.isEmpty) {
      return level.downgraded;
    }
    return level;
  }

  /// Perfil conservador para navegadores.
  ///
  /// El nivel máximo posible en Web es [high]: el navegador comparte CPU y
  /// memoria con la pestaña, `navigator.deviceMemory` está limitado (y suele
  /// redondearse a 8 GB como máximo) y no hay acceso fiable a RAM libre real.
  static HardwareCapabilityLevel classifyWeb({
    required int hardwareConcurrency,
    double? deviceMemoryGb,
    required int viewportWidth,
    required int viewportHeight,
    required bool hasMediaRecording,
    required bool hasMediaSource,
  }) {
    final cores = hardwareConcurrency < 1 ? 1 : hardwareConcurrency;
    // Si el navegador no expone deviceMemory (Firefox/Safari), se asume 4 GB.
    final memoryGb = deviceMemoryGb == null || deviceMemoryGb <= 0
        ? 4.0
        : deviceMemoryGb;
    final hasComfortableViewport =
        viewportWidth >= 1024 && viewportHeight >= 600;

    if (cores >= 8 &&
        memoryGb >= 8 &&
        hasMediaRecording &&
        hasMediaSource &&
        hasComfortableViewport) {
      return HardwareCapabilityLevel.high;
    }
    if (cores >= 4 && memoryGb >= 4 && hasMediaRecording) {
      return HardwareCapabilityLevel.medium;
    }
    return HardwareCapabilityLevel.low;
  }
}
