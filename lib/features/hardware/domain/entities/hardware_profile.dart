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

/// Diagnóstico resumido del hardware, navegador y códecs disponibles.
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
    this.supportedVideoCodecs = const <String>[],
    this.supportedAudioCodecs = const <String>[],
    this.codecsProbed = false,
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

  /// Capacidades de medios detectadas (por ejemplo, códecs soportados).
  final List<String> mediaCapabilities;

  /// Códecs de video detectados (`h264`, `vp9`, `av1`).
  final List<String> supportedVideoCodecs;

  /// Códecs de audio detectados (`mp3`, `aac`, `opus`).
  final List<String> supportedAudioCodecs;

  /// `true` si la sonda de códecs se ejecutó y su resultado es fiable.
  final bool codecsProbed;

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

  bool supportsVideoCodec(String id) => supportedVideoCodecs.any(
    (codec) => codec.toLowerCase() == id.toLowerCase(),
  );

  bool supportsAudioCodec(String id) => supportedAudioCodecs.any(
    (codec) => codec.toLowerCase() == id.toLowerCase(),
  );

  /// Recomendaciones técnicas de códec según el perfil detectado.
  List<String> get codecRecommendations => <String>[
    'H.264 (AVC) hasta 1080p: máxima compatibilidad para edición y reproducción en navegadores, móviles y escritorio.',
    if (level.isAtLeast(HardwareCapabilityLevel.medium))
      'VP9/WebM: buena eficiencia para 4K en Web y escritorio; consume más CPU al codificar que H.264.'
    else
      'VP9/WebM: eficiente para WebM, pero en un perfil bajo conviene mantener 720p o menos.',
    if (level.isAtLeast(HardwareCapabilityLevel.high))
      'AV1: mejor compresión para 4K/8K y archivos más pequeños; la codificación es más lenta y requiere hardware reciente para reproducir con fluidez.'
    else
      'AV1: reservado para perfiles altos; en este equipo puede tardar bastante o no reproducirse con fluidez.',
    if (isWeb)
      'En Web el renderizado local está limitado por la pestaña; para 2K/4K/8K o AV1 es preferible delegar en un worker/backend propio o usar el cliente de escritorio.'
    else if (codecsProbed && supportedVideoCodecs.isEmpty)
      'No se detectaron codificadores de video locales; instala FFmpeg con libx264/libvpx-vp9/libsvtav1 o usa un worker remoto.',
  ];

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
    'supported_video_codecs': supportedVideoCodecs,
    'supported_audio_codecs': supportedAudioCodecs,
    'codecs_probed': codecsProbed,
    'notes': notes,
  };

  static String _formatGiB(int mb) {
    final gib = mb / 1024;
    final decimals = gib >= 10 || gib == gib.roundToDouble() ? 0 : 1;
    return '${gib.toStringAsFixed(decimals)} GB';
  }
}
