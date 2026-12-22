/// Clasificación del entorno de ejecución desde el punto de vista del hardware.
enum HardwarePlatformKind { web, desktop, mobile }

/// Nivel de capacidad calculado a partir de los recursos detectados.
enum HardwareCapabilityLevel { low, medium, high, extreme }

extension HardwareCapabilityLevelX on HardwareCapabilityLevel {
  /// Etiqueta legible en español para la interfaz.
  String get label => switch (this) {
    HardwareCapabilityLevel.low => 'Baja',
    HardwareCapabilityLevel.medium => 'Media',
    HardwareCapabilityLevel.high => 'Alta',
    HardwareCapabilityLevel.extreme => 'Extrema',
  };

  /// `true` si este nivel es igual o superior a [other].
  bool isAtLeast(HardwareCapabilityLevel other) => index >= other.index;

  /// Devuelve el nivel inmediatamente inferior, sin bajar de [low].
  HardwareCapabilityLevel get downgraded => switch (this) {
    HardwareCapabilityLevel.extreme => HardwareCapabilityLevel.high,
    HardwareCapabilityLevel.high => HardwareCapabilityLevel.medium,
    HardwareCapabilityLevel.medium => HardwareCapabilityLevel.low,
    HardwareCapabilityLevel.low => HardwareCapabilityLevel.low,
  };
}

/// Diagnóstico resumido del hardware o navegador donde se ejecuta Open Mux.
class HardwareProfile {
  const HardwareProfile({
    required this.platformKind,
    required this.level,
    required this.cpuCores,
    this.totalMemoryMb,
    this.availableMemoryMb,
    this.viewportWidth,
    this.viewportHeight,
    this.devicePixelRatio,
    this.operatingSystem,
    this.architecture,
    this.mediaCapabilities = const <String>[],
    this.notes = const <String>[],
  });

  final HardwarePlatformKind platformKind;
  final HardwareCapabilityLevel level;

  /// Núcleos lógicos de CPU detectados (o `hardwareConcurrency` en Web).
  final int cpuCores;

  /// Memoria física total en MiB, si el entorno la expone.
  final int? totalMemoryMb;

  /// Memoria disponible aproximada en MiB, si el entorno la expone.
  final int? availableMemoryMb;

  /// Dimensiones de la ventana del navegador (solo Web).
  final int? viewportWidth;
  final int? viewportHeight;
  final double? devicePixelRatio;

  final String? operatingSystem;
  final String? architecture;

  /// Capacidades de medios detectadas (por ejemplo, códecs soportados por el navegador).
  final List<String> mediaCapabilities;

  /// Observaciones técnicas sobre la detección o las suposiciones aplicadas.
  final List<String> notes;

  bool get isWeb => platformKind == HardwarePlatformKind.web;

  String get platformLabel => switch (platformKind) {
    HardwarePlatformKind.web => 'Web (navegador)',
    HardwarePlatformKind.desktop => 'Escritorio',
    HardwarePlatformKind.mobile => 'Móvil',
  };

  String get cpuLabel =>
      '$cpuCores ${cpuCores == 1 ? 'núcleo lógico' : 'núcleos lógicos'}';

  String get memoryLabel {
    final total = totalMemoryMb;
    if (total == null) return 'No accesible en este entorno';
    final totalText = _formatGiB(total);
    final available = availableMemoryMb;
    if (available == null) return '$totalText totales';
    return '$totalText totales · ${_formatGiB(available)} disponibles';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'platform_kind': platformKind.name,
    'level': level.name,
    'cpu_cores': cpuCores,
    'total_memory_mb': totalMemoryMb,
    'available_memory_mb': availableMemoryMb,
    'viewport_width': viewportWidth,
    'viewport_height': viewportHeight,
    'device_pixel_ratio': devicePixelRatio,
    'operating_system': operatingSystem,
    'architecture': architecture,
    'media_capabilities': mediaCapabilities,
    'notes': notes,
  };

  static String _formatGiB(int mb) {
    final gib = mb / 1024;
    final decimals = gib >= 10 || gib == gib.roundToDouble() ? 0 : 1;
    return '${gib.toStringAsFixed(decimals)} GB';
  }
}
