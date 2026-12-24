/// Entorno de ejecución relevante para decidir la estrategia de motores.
enum EnginePlatform { web, desktop, mobile }

/// Plan declarativo de prioridad de motores y capacidades de respaldo.
///
/// Regla de producto:
/// - Web y móvil siempre usan motores remotos primero y nunca instalan
///   binarios nativos.
/// - Escritorio usa remoto primero cuando hay un worker/Cobalt configurado y
///   cae al motor local (con descarga bajo demanda de yt-dlp/FFmpeg). Si no hay
///   remoto configurado, el motor local es el principal.
class EngineStrategyPlan {
  const EngineStrategyPlan({
    required this.platform,
    required this.remoteFirst,
    required this.canUseLocalEngine,
    required this.canInstallDependencies,
    required this.engineOrder,
    this.fallbackGuidance = const <String>[],
  });

  final EnginePlatform platform;
  final bool remoteFirst;
  final bool canUseLocalEngine;
  final bool canInstallDependencies;

  /// Orden deseado de motores (`worker`, `cobalt`, `local`) para el modo auto.
  final List<String> engineOrder;

  /// Alternativas mostradas al usuario en Web cuando falla el remoto.
  final List<String> fallbackGuidance;

  bool get hasLocalEngine => engineOrder.contains('local');
}

/// Política determinista y testeable para ordenar motores según plataforma.
class EngineStrategyPolicy {
  const EngineStrategyPolicy();

  static const List<String> webFallbackGuidance = <String>[
    'Reintentar la inspección o el procesamiento.',
    'Cambiar la instancia o la URL del worker/Cobalt en Ajustes.',
    'Limitar la exportación a perfiles ligeros (por ejemplo, 480p o 720p a 30 fps).',
    'Usar el cliente de escritorio para procesar en local con yt-dlp + FFmpeg.',
  ];

  static const List<String> desktopInstallGuidance = <String>[
    'Descargar e instalar yt-dlp y FFmpeg en la carpeta de datos de Open Mux (verificación SHA-256 y de versión).',
    'También puedes configurar un worker o una instancia de Cobalt en Ajustes.',
  ];

  EngineStrategyPlan plan({
    required EnginePlatform platform,
    required bool hasWorker,
    required bool hasCobalt,
    bool hasOmniRoute = false,
    bool fallbackEnabled = true,
  }) {
    final remotes = <String>[
      if (hasWorker) 'worker',
      if (hasCobalt) 'cobalt',
      if (hasOmniRoute) 'omniroute',
    ];
    final canUseLocal = platform == EnginePlatform.desktop;
    final canInstall = platform == EnginePlatform.desktop;
    final remoteFirst =
        platform != EnginePlatform.desktop || remotes.isNotEmpty;
    var order = <String>[
      if (remoteFirst) ...remotes,
      if (canUseLocal) 'local',
      if (!remoteFirst) ...remotes,
    ];
    if (!fallbackEnabled && order.isNotEmpty) {
      order = order.sublist(0, 1);
    }
    return EngineStrategyPlan(
      platform: platform,
      remoteFirst: remoteFirst,
      canUseLocalEngine: canUseLocal,
      canInstallDependencies: canInstall,
      engineOrder: List<String>.unmodifiable(order),
      fallbackGuidance: platform == EnginePlatform.web
          ? webFallbackGuidance
          : (platform == EnginePlatform.desktop
                ? desktopInstallGuidance
                : const <String>[]),
    );
  }
}
