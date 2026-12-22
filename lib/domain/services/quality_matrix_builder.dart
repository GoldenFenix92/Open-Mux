import '../entities/hardware_profile.dart';
import '../entities/output_catalog.dart';
import '../entities/output_quality_matrix.dart';
import '../entities/quality_option.dart';

/// Construye la matriz de calidades habilitadas/advertidas/bloqueadas para un
/// [HardwareProfile] concreto.
///
/// Reglas generales:
/// - Cada opción tiene un nivel mínimo para habilitarse y otro para no advertir.
/// - En Web el perfil es conservador (nunca `extreme`) y varias opciones
///   pesadas siempre requieren advertencia; 8K y 120 fps se bloquean en Web.
/// - Las opciones bloqueadas nunca marcadas con `requiresWarning`.
class QualityMatrixBuilder {
  const QualityMatrixBuilder();

  OutputQualityMatrix build(HardwareProfile profile) {
    return OutputQualityMatrix(
      profile: profile,
      videoContainers: OutputCatalog.videoContainers
          .map((option) => _evaluateContainer(option, profile))
          .toList(growable: false),
      resolutions: OutputCatalog.resolutions
          .map((option) => _evaluateResolution(option, profile))
          .toList(growable: false),
      frameRates: OutputCatalog.frameRates
          .map((option) => _evaluateFrameRate(option, profile))
          .toList(growable: false),
      mp3Bitrates: OutputCatalog.mp3Bitrates
          .map((option) => _evaluateMp3(option, profile))
          .toList(growable: false),
    );
  }

  EvaluatedQualityOption _evaluateContainer(
    QualityOption option,
    HardwareProfile profile,
  ) {
    final isWeb = profile.isWeb;
    final container = option.container!;
    final hasWebmSupport = profile.mediaCapabilities.any(
      (capability) => capability.toLowerCase().contains('webm'),
    );

    switch (container) {
      case VideoContainer.mp4:
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: HardwareCapabilityLevel.low,
          minNoWarning: HardwareCapabilityLevel.low,
          baseReason: option.description,
        );
      case VideoContainer.webm:
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: HardwareCapabilityLevel.low,
          minNoWarning: HardwareCapabilityLevel.low,
          forceWarning: isWeb && !hasWebmSupport,
          baseReason: option.description,
          webWarningReason:
              'El navegador no reporta soporte nativo para WebM; la reproducción dentro del navegador puede fallar aunque la conversión se delegue al worker.',
        );
      case VideoContainer.mkv:
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: HardwareCapabilityLevel.low,
          minNoWarning: HardwareCapabilityLevel.low,
          webAlwaysWarning: true,
          baseReason: option.description,
          webWarningReason:
              'MKV no se reproduce de forma nativa en la mayoría de navegadores; probablemente necesites un reproductor externo o convertir el resultado.',
        );
      case VideoContainer.mov:
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: HardwareCapabilityLevel.low,
          minNoWarning: HardwareCapabilityLevel.low,
          webAlwaysWarning: true,
          baseReason: option.description,
          webWarningReason:
              'MOV puede no reproducirse directamente en el navegador; usa un reproductor compatible o convierte a MP4/WebM.',
        );
    }
  }

  EvaluatedQualityOption _evaluateResolution(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;
    const high = HardwareCapabilityLevel.high;
    const extreme = HardwareCapabilityLevel.extreme;

    return switch (option.id) {
      OutputCatalog.id360p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Resolución SD ligera: carga mínima de CPU y memoria; adecuada para dispositivos limitados.',
      ),
      OutputCatalog.id480p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Resolución SD+ con bajo consumo: buena opción para equipos modestos o muchos trabajos simultáneos.',
      ),
      OutputCatalog.id720p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: medium,
        baseReason:
            'Alta definición estándar (1280×720) con un equilibrio razonable entre calidad y carga de trabajo.',
        warningReason:
            'En un perfil bajo, escalar y codificar a 720p puede ralentizar el dispositivo; si notas lentitud, reduce a 480p o cierra otras aplicaciones.',
      ),
      OutputCatalog.id1080p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: medium,
        minNoWarning: high,
        webMinEnabled: medium,
        webAlwaysWarning: true,
        baseReason: 'Full HD (1920×1080) con buena relación calidad/tamaño.',
        warningReason:
            'La codificación Full HD en un perfil medio consume varios núcleos y puede elevar la temperatura del dispositivo.',
        webWarningReason:
            'Renderizar Full HD en el navegador consume RAM y CPU de la pestaña; el navegador puede ralentizarse o quedarse sin memoria.',
      ),
      OutputCatalog.id1440p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: high,
        minNoWarning: extreme,
        webMinEnabled: high,
        webAlwaysWarning: true,
        baseReason: 'Quad HD (2560×1440), pensado para pantallas grandes y contenido detallado.',
        warningReason:
            '2K requiere capacidad alta sostenida; en un perfil alto el proceso puede tardar bastante y usar varios GB de memoria.',
        webWarningReason:
            '2K en el navegador es un proceso pesado: la pestaña puede consumir mucha memoria y volverse lenta o inestable.',
      ),
      OutputCatalog.id2160p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: high,
        minNoWarning: extreme,
        webMinEnabled: high,
        webAlwaysWarning: true,
        baseReason: 'Ultra HD (3840×2160), una calidad exigente para contenido de alta definición.',
        warningReason:
            '4K UHD es una calidad exigente: usa mucha memoria y CPU; en un perfil alto conviene supervisar el proceso y evitar tareas simultáneas.',
        webWarningReason:
            '4K UHD en el navegador puede agotar la memoria de la pestaña y bloquear la interfaz; para esta calidad es preferible el cliente de escritorio o un worker dedicado.',
      ),
      OutputCatalog.id4320p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: high,
        minNoWarning: extreme,
        disableOnWeb: true,
        disabledOnWebReason:
            'Bloqueada en Web: 8K (4320p) excede el rango práctico de memoria y cómputo de un navegador. Usa el cliente de escritorio o un worker dedicado.',
        baseReason:
            'Calidad extrema (7680×4320) reservada para equipos de gama alta y flujos de trabajo dedicados.',
        warningReason:
            '8K es una calidad extrema: incluso en un perfil alto puede tardar mucho y consumir toda la memoria disponible.',
      ),
      _ => throw StateError('Resolución no registrada en el catálogo: ${option.id}'),
    };
  }

  EvaluatedQualityOption _evaluateFrameRate(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;
    const high = HardwareCapabilityLevel.high;
    const extreme = HardwareCapabilityLevel.extreme;

    return switch (option.id) {
      OutputCatalog.id30fps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Tasa estándar (30 fps): menor carga de codificación y reproducción fluida para la mayoría del contenido.',
      ),
      OutputCatalog.id60fps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: medium,
        minNoWarning: high,
        webMinEnabled: medium,
        webAlwaysWarning: true,
        baseReason:
            'Tasa fluida (60 fps): duplica el trabajo de codificación respecto a 30 fps.',
        warningReason:
            '60 fps duplica el trabajo por fotograma; en un perfil medio puede provocar pérdida de fluidez o mayor consumo energético.',
        webWarningReason:
            '60 fps en el navegador es un proceso pesado: duplica el trabajo por fotograma y puede saturar la pestaña, sobre todo combinado con resoluciones altas.',
      ),
      OutputCatalog.id120fps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: high,
        minNoWarning: extreme,
        disableOnWeb: true,
        disabledOnWebReason:
            'Bloqueada en Web: 120 fps es una tasa extrema no disponible en el navegador. Usa el cliente de escritorio o un worker dedicado para contenido de alto movimiento.',
        baseReason:
            'Tasa extrema (120 fps) pensada para hardware de gama alta y contenido de alto movimiento.',
        warningReason:
            '120 fps es una tasa extrema: en un perfil alto puede no mantenerse la fluidez ni la velocidad de codificación esperada.',
      ),
      _ => throw StateError('Tasa de cuadros no registrada: ${option.id}'),
    };
  }

  EvaluatedQualityOption _evaluateMp3(QualityOption option, HardwareProfile profile) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;

    return switch (option.id) {
      OutputCatalog.id128kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'MP3 128 kbps: calidad estándar y bajo consumo; adecuada para voz o notas de audio.',
      ),
      OutputCatalog.id192kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'MP3 192 kbps: equilibrio entre calidad y tamaño; recomendada para la mayoría de usos.',
      ),
      OutputCatalog.id256kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'MP3 256 kbps: alta fidelidad con un coste de CPU moderado.',
      ),
      OutputCatalog.id320kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: medium,
        webAlwaysWarning: true,
        baseReason:
            'MP3 320 kbps: máxima calidad del códec MP3; útil si necesitas preservar el mayor detalle posible.',
        warningReason:
            'En un perfil bajo, codificar a 320 kbps puede resultar lento si ejecutas varias tareas a la vez.',
        webWarningReason:
            'En Web, la codificación a 320 kbps compite por CPU con la pestaña; con varias tareas puede reducir la fluidez de la interfaz.',
      ),
      _ => throw StateError('Bitrate MP3 no registrado: ${option.id}'),
    };
  }

  EvaluatedQualityOption _evaluate({
    required QualityOption option,
    required HardwareProfile profile,
    required HardwareCapabilityLevel minEnabled,
    required HardwareCapabilityLevel minNoWarning,
    required String baseReason,
    HardwareCapabilityLevel? webMinEnabled,
    HardwareCapabilityLevel? webMinNoWarning,
    bool webAlwaysWarning = false,
    bool disableOnWeb = false,
    String? disabledOnWebReason,
    String? warningReason,
    String? webWarningReason,
    bool forceWarning = false,
  }) {
    final isWeb = profile.isWeb;
    final level = profile.level;

    if (isWeb && disableOnWeb) {
      return EvaluatedQualityOption(
        option: option,
        enabled: false,
        requiresWarning: false,
        reason:
            disabledOnWebReason ??
            'Bloqueada en Web: ${option.label} excede el perfil conservador del navegador.',
      );
    }

    final requiredLevel = isWeb ? (webMinEnabled ?? minEnabled) : minEnabled;
    final profileText = isWeb ? 'perfil web ${level.label}' : 'perfil ${level.label}';

    if (!level.isAtLeast(requiredLevel)) {
      final environment = isWeb
          ? 'el perfil conservador del navegador'
          : 'este dispositivo';
      return EvaluatedQualityOption(
        option: option,
        enabled: false,
        requiresWarning: false,
        reason:
            'Bloqueada: ${option.label} requiere capacidad ${requiredLevel.label} o superior para $environment; se detectó $profileText (${profile.cpuLabel}). $baseReason',
      );
    }

    final warningThreshold = isWeb
        ? (webMinNoWarning ?? minNoWarning)
        : minNoWarning;
    final requiresWarning = forceWarning ||
        (isWeb && webAlwaysWarning) ||
        !level.isAtLeast(warningThreshold);

    if (requiresWarning) {
      final specificReason = isWeb
          ? (webWarningReason ?? warningReason)
          : warningReason;
      final detail = specificReason ?? baseReason;
      final intro = isWeb
          ? 'Habilitada con advertencia para $profileText: el navegador comparte CPU y memoria con la pestaña y puede ralentizarse o quedarse sin recursos.'
          : 'Habilitada con advertencia para $profileText: el proceso puede consumir más CPU/RAM de lo recomendado y tardar más.';
      return EvaluatedQualityOption(
        option: option,
        enabled: true,
        requiresWarning: true,
        reason: '$intro $detail',
      );
    }

    return EvaluatedQualityOption(
      option: option,
      enabled: true,
      requiresWarning: false,
      reason: 'Habilitada para $profileText. $baseReason',
    );
  }
}
