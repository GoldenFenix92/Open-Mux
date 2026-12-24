import './quality_option.dart';

/// Catálogo neutral de opciones de salida disponibles en Open Mux.
///
/// Las opciones son independientes del hardware; el [QualityMatrixBuilder]
/// decide después cuáles se habilitan, advierten o bloquean.
abstract final class OutputCatalog {
  static const String idMp4 = 'mp4';
  static const String idWebm = 'webm';
  static const String idMkv = 'mkv';
  static const String idMov = 'mov';

  static const String idH264 = 'h264';
  static const String idVp9 = 'vp9';
  static const String idAv1 = 'av1';

  static const String id360p = '360p';
  static const String id480p = '480p';
  static const String id720p = '720p';
  static const String id1080p = '1080p';
  static const String id1440p = '1440p';
  static const String id2160p = '2160p';
  static const String id4320p = '4320p';

  static const String id30fps = '30fps';
  static const String id60fps = '60fps';
  static const String id120fps = '120fps';

  static const String idMp3 = 'mp3';
  static const String idM4a = 'm4a';
  static const String idOpus = 'opus';

  static const String id128kbps = '128kbps';
  static const String id192kbps = '192kbps';
  static const String id256kbps = '256kbps';
  static const String id320kbps = '320kbps';

  static const List<QualityOption> videoContainers = <QualityOption>[
    QualityOption(
      id: idMp4,
      label: 'MP4',
      description:
          'Contenedor MP4 con video H.264/AV1 y audio AAC: la mayor compatibilidad entre navegadores, móviles y escritorio.',
      dimension: QualityDimension.videoContainer,
      container: VideoContainer.mp4,
    ),
    QualityOption(
      id: idWebm,
      label: 'WebM',
      description:
          'Contenedor abierto WebM (VP9/AV1 + Opus): buen equilibrio entre calidad y compresión para web.',
      dimension: QualityDimension.videoContainer,
      container: VideoContainer.webm,
    ),
    QualityOption(
      id: idMkv,
      label: 'MKV',
      description:
          'Contenedor Matroska: flexible para múltiples códecs (H.264, VP9, AV1), con soporte nativo limitado en navegadores.',
      dimension: QualityDimension.videoContainer,
      container: VideoContainer.mkv,
    ),
    QualityOption(
      id: idMov,
      label: 'MOV',
      description:
          'Contenedor QuickTime: orientado a H.264/AAC en el ecosistema Apple; otros reproductores pueden requerir conversión.',
      dimension: QualityDimension.videoContainer,
      container: VideoContainer.mov,
    ),
  ];

  static const List<QualityOption> videoCodecs = <QualityOption>[
    QualityOption(
      id: idH264,
      label: 'H.264 (AVC)',
      description:
          'Códec H.264/AVC: máxima compatibilidad de edición y reproducción hasta 1080p. Compatible con MP4, MKV y MOV.',
      dimension: QualityDimension.videoCodec,
      videoCodec: VideoCodec.h264,
    ),
    QualityOption(
      id: idVp9,
      label: 'VP9',
      description:
          'Códec VP9: buena eficiencia para WebM/MKV hasta 4K; requiere más CPU que H.264 al codificar.',
      dimension: QualityDimension.videoCodec,
      videoCodec: VideoCodec.vp9,
    ),
    QualityOption(
      id: idAv1,
      label: 'AV1',
      description:
          'Códec AV1: mejor compresión para 4K/8K y flujos modernos; codificación más lenta y hardware reciente para reproducción fluida.',
      dimension: QualityDimension.videoCodec,
      videoCodec: VideoCodec.av1,
    ),
  ];

  static const List<QualityOption> resolutions = <QualityOption>[
    QualityOption(
      id: id360p,
      label: '360p',
      description: 'Resolución SD (640×360). Carga mínima de CPU y memoria.',
      dimension: QualityDimension.videoResolution,
      width: 640,
      height: 360,
    ),
    QualityOption(
      id: id480p,
      label: '480p',
      description:
          'Resolución SD+ (854×480). Bajo consumo, adecuada para equipos modestos.',
      dimension: QualityDimension.videoResolution,
      width: 854,
      height: 480,
    ),
    QualityOption(
      id: id720p,
      label: '720p',
      description:
          'Alta definición estándar (1280×720). Buen equilibrio entre calidad y rendimiento.',
      dimension: QualityDimension.videoResolution,
      width: 1280,
      height: 720,
    ),
    QualityOption(
      id: id1080p,
      label: '1080p',
      description:
          'Full HD (1920×1080). Buena relación calidad/tamaño para la mayoría de pantallas.',
      dimension: QualityDimension.videoResolution,
      width: 1920,
      height: 1080,
    ),
    QualityOption(
      id: id1440p,
      label: '1440p (2K)',
      description:
          'Quad HD (2560×1440). Resolución alta con mayor exigencia de cómputo y memoria.',
      dimension: QualityDimension.videoResolution,
      width: 2560,
      height: 1440,
    ),
    QualityOption(
      id: id2160p,
      label: '2160p (4K)',
      description:
          'Ultra HD (3840×2160). Calidad exigente que requiere hardware potente y bastante memoria.',
      dimension: QualityDimension.videoResolution,
      width: 3840,
      height: 2160,
    ),
    QualityOption(
      id: id4320p,
      label: '4320p (8K)',
      description:
          'Calidad extrema (7680×4320). Pensada para equipos de gama alta y flujos de trabajo dedicados.',
      dimension: QualityDimension.videoResolution,
      width: 7680,
      height: 4320,
    ),
  ];

  static const List<QualityOption> frameRates = <QualityOption>[
    QualityOption(
      id: id30fps,
      label: '30 fps',
      description:
          'Tasa estándar (30 fps): menor carga de codificación por segundo.',
      dimension: QualityDimension.frameRate,
      fps: 30,
    ),
    QualityOption(
      id: id60fps,
      label: '60 fps',
      description:
          'Tasa fluida (60 fps): duplica el trabajo de codificación y renderizado.',
      dimension: QualityDimension.frameRate,
      fps: 60,
    ),
    QualityOption(
      id: id120fps,
      label: '120 fps',
      description:
          'Tasa extrema (120 fps): pensada para hardware de gama alta y contenido de alto movimiento.',
      dimension: QualityDimension.frameRate,
      fps: 120,
    ),
  ];

  static const List<QualityOption> audioFormats = <QualityOption>[
    QualityOption(
      id: idMp3,
      label: 'MP3',
      description:
          'Audio MP3 (libmp3lame): máxima compatibilidad en reproductores y dispositivos; CBR 128–320 kbps.',
      dimension: QualityDimension.audioFormat,
      audioFormat: AudioFormat.mp3,
    ),
    QualityOption(
      id: idM4a,
      label: 'M4A (AAC)',
      description:
          'Audio M4A con AAC: buena eficiencia y compatibilidad en Apple y navegadores modernos.',
      dimension: QualityDimension.audioFormat,
      audioFormat: AudioFormat.m4a,
    ),
    QualityOption(
      id: idOpus,
      label: 'Opus',
      description:
          'Audio Opus (contenedor .opus/Ogg): excelente calidad con menor bitrate; soporte variable en reproductores.',
      dimension: QualityDimension.audioFormat,
      audioFormat: AudioFormat.opus,
    ),
  ];

  static const List<QualityOption> audioBitrates = <QualityOption>[
    QualityOption(
      id: id128kbps,
      label: '128 kbps',
      description:
          '128 kbps: calidad estándar y bajo consumo; adecuada para voz o notas de audio.',
      dimension: QualityDimension.audioBitrate,
      bitrateKbps: 128,
    ),
    QualityOption(
      id: id192kbps,
      label: '192 kbps',
      description:
          '192 kbps: equilibrio entre calidad y tamaño; recomendada para uso general.',
      dimension: QualityDimension.audioBitrate,
      bitrateKbps: 192,
    ),
    QualityOption(
      id: id256kbps,
      label: '256 kbps',
      description: '256 kbps: alta fidelidad con consumo de CPU moderado.',
      dimension: QualityDimension.audioBitrate,
      bitrateKbps: 256,
    ),
    QualityOption(
      id: id320kbps,
      label: '320 kbps',
      description:
          '320 kbps: máxima calidad; mayor carga de CPU durante la codificación.',
      dimension: QualityDimension.audioBitrate,
      bitrateKbps: 320,
    ),
  ];

  /// Alias histórico usado por algunas vistas y pruebas.
  static const List<QualityOption> mp3Bitrates = audioBitrates;

  static bool isContainerCompatible(
    VideoContainer container,
    VideoCodec codec,
  ) {
    return switch (codec) {
      VideoCodec.h264 =>
        container == VideoContainer.mp4 ||
            container == VideoContainer.mkv ||
            container == VideoContainer.mov,
      VideoCodec.vp9 =>
        container == VideoContainer.webm || container == VideoContainer.mkv,
      VideoCodec.av1 =>
        container == VideoContainer.mp4 ||
            container == VideoContainer.webm ||
            container == VideoContainer.mkv,
    };
  }

  static List<VideoContainer> compatibleContainers(VideoCodec codec) {
    return VideoContainer.values
        .where((container) => isContainerCompatible(container, codec))
        .toList(growable: false);
  }

  static List<VideoCodec> compatibleCodecs(VideoContainer container) {
    return VideoCodec.values
        .where((codec) => isContainerCompatible(container, codec))
        .toList(growable: false);
  }
}
