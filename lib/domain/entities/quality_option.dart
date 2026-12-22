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

/// Dimensión a la que pertenece una opción de calidad de salida.
enum QualityDimension { videoContainer, videoResolution, frameRate, mp3Bitrate }

extension QualityDimensionX on QualityDimension {
  String get label => switch (this) {
    QualityDimension.videoContainer => 'Contenedor',
    QualityDimension.videoResolution => 'Resolución',
    QualityDimension.frameRate => 'Tasa de cuadros',
    QualityDimension.mp3Bitrate => 'Bitrate MP3',
  };
}

/// Definición inmutable de una opción de salida (contendor, resolución, fps o kbps).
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

  /// Especificación técnica corta para mostrar junto a la etiqueta.
  String get specification => switch (dimension) {
    QualityDimension.videoContainer =>
      'Contenedor .${container?.extension ?? ''}',
    QualityDimension.videoResolution => '$width×$height px',
    QualityDimension.frameRate => '$fps fps',
    QualityDimension.mp3Bitrate => '$bitrateKbps kbps CBR',
  };
}

/// Resultado de evaluar una [QualityOption] contra un perfil de hardware.
///
/// Cada opción expone siempre los tres campos exigidos por la matriz:
/// - [enabled]: si puede seleccionarse.
/// - [requiresWarning]: si debe confirmarse conscientemente antes de usarla.
/// - [reason]: explicación técnica legible de la decisión.
class EvaluatedQualityOption {
  const EvaluatedQualityOption({
    required this.option,
    required this.enabled,
    required this.requiresWarning,
    required this.reason,
  });

  final QualityOption option;
  final bool enabled;
  final bool requiresWarning;
  final String reason;

  bool get isBlocked => !enabled;

  /// Una opción solo requiere confirmación si está habilitada y marcada con advertencia.
  bool get requiresConfirmation => enabled && requiresWarning;
}
