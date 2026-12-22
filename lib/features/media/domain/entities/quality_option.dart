/// Contenedores de video soportados por el modelo de exportación.
enum VideoContainer {
  mp4(extension: 'mp4', displayName: 'MP4'),
  webm(extension: 'webm', displayName: 'WebM'),
  mkv(extension: 'mkv', displayName: 'MKV'),
  mov(extension: 'mov', displayName: 'MOV');

  const VideoContainer({required this.extension, required this.displayName});

  final String extension;
  final String displayName;
}

/// Códecs de video soportados por Open Mux.
enum VideoCodec {
  h264(
    id: 'h264',
    displayName: 'H.264',
    encoder: 'libx264',
    summary: 'Máxima compatibilidad para edición y reproducción.',
  ),
  vp9(
    id: 'vp9',
    displayName: 'VP9',
    encoder: 'libvpx-vp9',
    summary: 'Buena eficiencia para WebM y hasta 4K.',
  ),
  av1(
    id: 'av1',
    displayName: 'AV1',
    encoder: 'libsvtav1',
    summary: 'Mejor compresión para 4K/8K; codificación más lenta.',
  );

  const VideoCodec({
    required this.id,
    required this.displayName,
    required this.encoder,
    required this.summary,
  });

  final String id;
  final String displayName;
  final String encoder;
  final String summary;
}

/// Formatos de audio soportados por Open Mux.
enum AudioFormat {
  mp3(
    id: 'mp3',
    extension: 'mp3',
    displayName: 'MP3',
    encoder: 'libmp3lame',
    summary: 'Máxima compatibilidad; CBR 128–320 kbps.',
  ),
  m4a(
    id: 'm4a',
    extension: 'm4a',
    displayName: 'M4A (AAC)',
    encoder: 'aac',
    summary: 'Buena eficiencia y compatibilidad en Apple y navegadores.',
  ),
  opus(
    id: 'opus',
    extension: 'opus',
    displayName: 'Opus',
    encoder: 'libopus',
    summary: 'Excelente calidad con menor bitrate; soporte variable.',
  );

  const AudioFormat({
    required this.id,
    required this.extension,
    required this.displayName,
    required this.encoder,
    required this.summary,
  });

  final String id;
  final String extension;
  final String displayName;
  final String encoder;
  final String summary;
}

/// Dimensión a la que pertenece una opción de calidad de salida.
enum QualityDimension {
  videoContainer,
  videoCodec,
  videoResolution,
  frameRate,
  audioFormat,
  audioBitrate,
}

extension QualityDimensionX on QualityDimension {
  String get label => switch (this) {
    QualityDimension.videoContainer => 'Contenedor',
    QualityDimension.videoCodec => 'Códec de video',
    QualityDimension.videoResolution => 'Resolución',
    QualityDimension.frameRate => 'Tasa de cuadros',
    QualityDimension.audioFormat => 'Formato de audio',
    QualityDimension.audioBitrate => 'Bitrate de audio',
  };
}

/// Definición inmutable de una opción de salida.
class QualityOption {
  const QualityOption({
    required this.id,
    required this.label,
    required this.description,
    required this.dimension,
    this.width,
    this.height,
    this.fps,
    this.bitrateKbps,
    this.container,
    this.videoCodec,
    this.audioFormat,
  });

  final String id;
  final String label;
  final String description;
  final QualityDimension dimension;
  final int? width;
  final int? height;
  final int? fps;
  final int? bitrateKbps;
  final VideoContainer? container;
  final VideoCodec? videoCodec;
  final AudioFormat? audioFormat;

  /// Especificación técnica corta para mostrar junto a la etiqueta.
  String get specification => switch (dimension) {
    QualityDimension.videoContainer =>
      'Contenedor .${container?.extension ?? ''}',
    QualityDimension.videoCodec => '.${videoCodec?.encoder ?? ''}',
    QualityDimension.videoResolution => '$width×$height px',
    QualityDimension.frameRate => '$fps fps',
    QualityDimension.audioFormat => '.${audioFormat?.extension ?? ''}',
    QualityDimension.audioBitrate => '$bitrateKbps kbps CBR',
  };
}

/// Resultado de evaluar una [QualityOption] contra un perfil de hardware.
///
/// Cada opción expone siempre:
/// - [enabled]: si puede seleccionarse.
/// - [requiresWarning]: si debe confirmarse conscientemente antes de usarla.
/// - [codecNote]: recomendación técnica de códec o compatibilidad.
/// - [reason]: explicación legible de la decisión.
class EvaluatedQualityOption {
  const EvaluatedQualityOption({
    required this.option,
    required this.enabled,
    required this.requiresWarning,
    required this.reason,
    this.codecNote = '',
  });

  final QualityOption option;
  final bool enabled;
  final bool requiresWarning;
  final String reason;
  final String codecNote;

  bool get isBlocked => !enabled;

  /// Una opción solo requiere confirmación si está habilitada y advertida.
  bool get requiresConfirmation => enabled && requiresWarning;
}
