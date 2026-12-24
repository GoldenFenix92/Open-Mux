import '../../../hardware/domain/entities/hardware_profile.dart';
import '../entities/output_catalog.dart';
import '../entities/output_quality_matrix.dart';
import '../entities/quality_option.dart';

/// Construye la matriz de calidades habilitadas/advertidas/bloqueadas para un
/// [HardwareProfile] concreto.
///
/// Reglas generales:
/// - Cada opción expone `enabled`, `requiresWarning`, `codecNote` y `reason`.
/// - En Web el perfil es conservador (nunca `extreme`) y varias opciones
///   pesadas siempre requieren advertencia; 8K y 120 fps se bloquean en Web.
/// - Las opciones bloqueadas nunca se marcan con `requiresWarning`.
/// - El soporte real de códecs detectado (`supportedVideoCodecs` /
///   `supportedAudioCodecs`) añade advertencias cuando falta un códec.
class QualityMatrixBuilder {
  const QualityMatrixBuilder();

  OutputQualityMatrix build(HardwareProfile profile) {
    return OutputQualityMatrix(
      profile: profile,
      videoContainers: OutputCatalog.videoContainers
          .map((option) => _evaluateContainer(option, profile))
          .toList(growable: false),
      videoCodecs: OutputCatalog.videoCodecs
          .map((option) => _evaluateCodec(option, profile))
          .toList(growable: false),
      resolutions: OutputCatalog.resolutions
          .map((option) => _evaluateResolution(option, profile))
          .toList(growable: false),
      frameRates: OutputCatalog.frameRates
          .map((option) => _evaluateFrameRate(option, profile))
          .toList(growable: false),
      audioFormats: OutputCatalog.audioFormats
          .map((option) => _evaluateAudioFormat(option, profile))
          .toList(growable: false),
      audioBitrates: OutputCatalog.audioBitrates
          .map((option) => _evaluateAudioBitrate(option, profile))
          .toList(growable: false),
    );
  }

  EvaluatedQualityOption _evaluateContainer(
    QualityOption option,
    HardwareProfile profile,
  ) {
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
          codecNote:
              'MP4: compatible con H.264 (máxima compatibilidad) y AV1; audio AAC. Recomendado para editar y compartir.',
        );
      case VideoContainer.webm:
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: HardwareCapabilityLevel.low,
          minNoWarning: HardwareCapabilityLevel.low,
          forceWarning: profile.isWeb && !hasWebmSupport,
          baseReason: option.description,
          codecNote:
              'WebM: pensado para VP9 o AV1 con audio Opus; ideal para web y archivos más ligeros.',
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
          codecNote:
              'MKV: contenedor flexible que admite H.264, VP9 y AV1; útil como archivo intermedio.',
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
          codecNote:
              'MOV: orientado a H.264 + AAC en el ecosistema Apple; para VP9/AV1 usa WebM, MKV o MP4.',
          webWarningReason:
              'MOV puede no reproducirse directamente en el navegador; usa un reproductor compatible o convierte a MP4/WebM.',
        );
    }
  }

  EvaluatedQualityOption _evaluateCodec(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;
    const high = HardwareCapabilityLevel.high;

    switch (option.videoCodec!) {
      case VideoCodec.h264:
        final missing =
            profile.codecsProbed &&
            !profile.supportsVideoCodec(OutputCatalog.idH264);
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: low,
          minNoWarning: low,
          baseReason: option.description,
          codecNote:
              'H.264 (AVC): máxima compatibilidad de edición y reproducción; recomendado hasta 1080p. Usa MP4, MKV o MOV.',
          forceWarning: missing,
          warningReason:
              'No se detectó soporte para H.264 en este entorno; un worker podría generarlo, pero la reproducción local puede fallar.',
          webWarningReason:
              'El navegador no reporta soporte para H.264; la salida podría no reproducirse aquí aunque el worker la genere.',
        );
      case VideoCodec.vp9:
        final missing =
            profile.codecsProbed &&
            !profile.supportsVideoCodec(OutputCatalog.idVp9);
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: low,
          minNoWarning: medium,
          webMinEnabled: low,
          webAlwaysWarning: true,
          baseReason: option.description,
          codecNote:
              'VP9: buena eficiencia para WebM/MKV hasta 4K; más lento de codificar que H.264. Requiere contenedor WebM o MKV.',
          forceWarning: missing,
          warningReason: missing
              ? 'No se detectó codificador VP9 en este entorno; el worker podría generarlo, pero la reproducción local puede fallar.'
              : 'VP9 consume más CPU que H.264 al codificar; en un perfil bajo puede ralentizar el equipo.',
          webWarningReason: missing
              ? 'El navegador no reporta soporte para VP9; la salida WebM podría no reproducirse aquí aunque el worker la genere.'
              : 'VP9 en el navegador exige más CPU y memoria que H.264; además el contenedor debe ser WebM o MKV.',
        );
      case VideoCodec.av1:
        final missing =
            profile.codecsProbed &&
            !profile.supportsVideoCodec(OutputCatalog.idAv1);
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: medium,
          minNoWarning: high,
          webMinEnabled: medium,
          webAlwaysWarning: true,
          baseReason: option.description,
          codecNote:
              'AV1: mejor compresión para 4K/8K; codificación más lenta y requiere hardware moderno o más tiempo de proceso. Usa MP4, WebM o MKV.',
          forceWarning: missing,
          warningReason: missing
              ? 'No se detectó codificador AV1 en este entorno; el worker podría generarlo, pero la reproducción local puede fallar o necesitar software.'
              : 'AV1 es más lento de codificar que H.264/VP9; en un perfil medio puede tardar bastante y usar varios núcleos.',
          webWarningReason: missing
              ? 'El navegador no reporta soporte para AV1; la salida podría no reproducirse aquí aunque el worker la genere.'
              : 'AV1 en el navegador es exigente: consume CPU/memoria de la pestaña y puede no reproducirse con fluidez en equipos sin decodificación hardware.',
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

    final codecNote = _resolutionCodecNote(option);

    return switch (option.id) {
      OutputCatalog.id360p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Resolución SD ligera: carga mínima de CPU y memoria; adecuada para dispositivos limitados.',
        codecNote: codecNote,
      ),
      OutputCatalog.id480p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Resolución SD+ con bajo consumo: buena opción para equipos modestos o muchos trabajos simultáneos.',
        codecNote: codecNote,
      ),
      OutputCatalog.id720p => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: medium,
        baseReason:
            'Alta definición estándar (1280×720) con un equilibrio razonable entre calidad y carga de trabajo.',
        codecNote: codecNote,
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
        codecNote: codecNote,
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
        baseReason:
            'Quad HD (2560×1440), pensado para pantallas grandes y contenido detallado.',
        codecNote: codecNote,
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
        baseReason:
            'Ultra HD (3840×2160), una calidad exigente para contenido de alta definición.',
        codecNote: codecNote,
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
        codecNote: codecNote,
        warningReason:
            '8K es una calidad extrema: incluso en un perfil alto puede tardar mucho y consumir toda la memoria disponible.',
      ),
      _ => throw StateError(
        'Resolución no registrada en el catálogo: ${option.id}',
      ),
    };
  }

  String _resolutionCodecNote(QualityOption option) {
    final height = option.height ?? 0;
    if (height >= 1080) {
      return 'Para 1080p/2K/4K/8K se recomienda VP9 (WebM) o AV1 (MP4/WebM) por su mejor compresión; H.264 sigue siendo la opción más compatible, sobre todo hasta 1080p.';
    }
    return 'H.264 es suficiente y maximiza la compatibilidad hasta 1080p; VP9/AV1 aportan eficiencia sobre todo a partir de 1080p.';
  }

  EvaluatedQualityOption _evaluateFrameRate(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;
    const high = HardwareCapabilityLevel.high;
    const extreme = HardwareCapabilityLevel.extreme;
    const codecNote =
        '30 fps es suficiente para la mayoría del contenido; 60/120 fps aumentan el trabajo de codificación. Elige un códec eficiente y vigila la CPU/RAM.';

    return switch (option.id) {
      OutputCatalog.id30fps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            'Tasa estándar (30 fps): menor carga de codificación y reproducción fluida para la mayoría del contenido.',
        codecNote: codecNote,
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
        codecNote: codecNote,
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
        codecNote: codecNote,
        warningReason:
            '120 fps es una tasa extrema: en un perfil alto puede no mantenerse la fluidez ni la velocidad de codificación esperada.',
      ),
      _ => throw StateError('Tasa de cuadros no registrada: ${option.id}'),
    };
  }

  EvaluatedQualityOption _evaluateAudioFormat(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;

    switch (option.audioFormat!) {
      case AudioFormat.mp3:
        final missingMp3 =
            profile.codecsProbed &&
            !profile.supportsAudioCodec(OutputCatalog.idMp3);
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: low,
          minNoWarning: low,
          forceWarning: missingMp3,
          warningReason:
              'No se detectó soporte para MP3 en este entorno; el archivo podría no reproducirse en algunos reproductores.',
          webWarningReason:
              'El navegador no reporta soporte para MP3; la reproducción dentro del navegador puede fallar aunque el worker genere el archivo.',
          baseReason: option.description,
          codecNote:
              'MP3 (libmp3lame): CBR 128–320 kbps; máxima compatibilidad en reproductores, coches y dispositivos antiguos.',
        );
      case AudioFormat.m4a:
        final missingM4a =
            profile.codecsProbed &&
            !profile.supportsAudioCodec(OutputCatalog.idM4a) &&
            !profile.supportsAudioCodec('aac');
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: low,
          minNoWarning: low,
          forceWarning: missingM4a,
          warningReason:
              'No se detectó soporte AAC/M4A en este entorno; el archivo podría no reproducirse en algunos reproductores.',
          webWarningReason:
              'El navegador no reporta soporte AAC/M4A; la reproducción dentro del navegador puede fallar aunque el worker genere el archivo.',
          baseReason: option.description,
          codecNote:
              'M4A/AAC: buena eficiencia y compatibilidad en Apple y navegadores; 192–256 kbps suele ser suficiente.',
        );
      case AudioFormat.opus:
        final missing =
            profile.codecsProbed &&
            !profile.supportsAudioCodec(OutputCatalog.idOpus);
        return _evaluate(
          option: option,
          profile: profile,
          minEnabled: low,
          minNoWarning: low,
          forceWarning: missing,
          baseReason: option.description,
          codecNote:
              'Opus (libopus): excelente calidad con menor bitrate; contenedor .opus/Ogg con soporte variable en reproductores.',
          warningReason:
              'No se detectó soporte para Opus en este entorno; el archivo podría no reproducirse en reproductores antiguos o en el navegador.',
          webWarningReason:
              'El navegador no reporta soporte para Opus; la reproducción dentro del navegador puede fallar aunque el worker genere el archivo.',
        );
    }
  }

  EvaluatedQualityOption _evaluateAudioBitrate(
    QualityOption option,
    HardwareProfile profile,
  ) {
    const low = HardwareCapabilityLevel.low;
    const medium = HardwareCapabilityLevel.medium;
    const codecNote =
        'La calidad real depende del códec: 192 kbps es un equilibrio razonable para MP3/AAC; Opus ofrece buena calidad desde 128 kbps.';

    return switch (option.id) {
      OutputCatalog.id128kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            '128 kbps: calidad estándar y bajo consumo; adecuada para voz o notas de audio.',
        codecNote: codecNote,
      ),
      OutputCatalog.id192kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason:
            '192 kbps: equilibrio entre calidad y tamaño; recomendada para la mayoría de usos.',
        codecNote: codecNote,
      ),
      OutputCatalog.id256kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: low,
        baseReason: '256 kbps: alta fidelidad con un coste de CPU moderado.',
        codecNote: codecNote,
      ),
      OutputCatalog.id320kbps => _evaluate(
        option: option,
        profile: profile,
        minEnabled: low,
        minNoWarning: medium,
        webAlwaysWarning: true,
        baseReason:
            '320 kbps: máxima calidad; útil si necesitas preservar el mayor detalle posible.',
        codecNote: codecNote,
        warningReason:
            'En un perfil bajo, codificar a 320 kbps puede resultar lento si ejecutas varias tareas a la vez.',
        webWarningReason:
            'En Web, la codificación a 320 kbps compite por CPU con la pestaña; con varias tareas puede reducir la fluidez de la interfaz.',
      ),
      _ => throw StateError('Bitrate de audio no registrado: ${option.id}'),
    };
  }

  EvaluatedQualityOption _evaluate({
    required QualityOption option,
    required HardwareProfile profile,
    required HardwareCapabilityLevel minEnabled,
    required HardwareCapabilityLevel minNoWarning,
    required String baseReason,
    required String codecNote,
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
        codecNote: codecNote,
        reason:
            disabledOnWebReason ??
            'Bloqueada en Web: ${option.label} excede el perfil conservador del navegador.',
      );
    }

    final requiredLevel = isWeb ? (webMinEnabled ?? minEnabled) : minEnabled;
    final profileText = isWeb
        ? 'perfil web ${level.label}'
        : 'perfil ${level.label}';

    if (!level.isAtLeast(requiredLevel)) {
      final environment = isWeb
          ? 'el perfil conservador del navegador'
          : 'este dispositivo';
      return EvaluatedQualityOption(
        option: option,
        enabled: false,
        requiresWarning: false,
        codecNote: codecNote,
        reason:
            'Bloqueada: ${option.label} requiere capacidad ${requiredLevel.label} o superior para $environment; se detectó $profileText (${profile.cpuLabel}). $baseReason',
      );
    }

    final warningThreshold = isWeb
        ? (webMinNoWarning ?? minNoWarning)
        : minNoWarning;
    final requiresWarning =
        forceWarning ||
        (isWeb && webAlwaysWarning) ||
        !level.isAtLeast(warningThreshold);

    if (requiresWarning) {
      final specificReason = isWeb
          ? (forceWarning
                ? webWarningReason ?? warningReason
                : webWarningReason ?? warningReason)
          : warningReason;
      final detail = specificReason ?? baseReason;
      final intro = isWeb
          ? 'Habilitada con advertencia para $profileText: el navegador comparte CPU y memoria con la pestaña y puede ralentizarse o quedarse sin recursos.'
          : 'Habilitada con advertencia para $profileText: el proceso puede consumir más CPU/RAM de lo recomendado y tardar más.';
      return EvaluatedQualityOption(
        option: option,
        enabled: true,
        requiresWarning: true,
        codecNote: codecNote,
        reason: '$intro $detail',
      );
    }

    return EvaluatedQualityOption(
      option: option,
      enabled: true,
      requiresWarning: false,
      codecNote: codecNote,
      reason: 'Habilitada para $profileText. $baseReason',
    );
  }
}
