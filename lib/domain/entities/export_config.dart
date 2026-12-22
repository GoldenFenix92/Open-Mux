import 'quality_option.dart';

/// Tipo de salida que se solicitará al backend de procesamiento.
enum ExportKind { video, audioMp3 }

extension ExportKindX on ExportKind {
  String get label => switch (this) {
    ExportKind.video => 'Video',
    ExportKind.audioMp3 => 'Audio MP3',
  };
}

/// Configuración de exportación seleccionada por el usuario.
sealed class ExportConfiguration {
  const ExportConfiguration();

  ExportKind get kind;

  /// Resumen legible para la interfaz y las tareas.
  String get summary;

  /// Nombre de archivo sugerido, ya saneado.
  String fileNameFor(String title);

  /// Representación JSON enviada al worker de procesamiento.
  Map<String, Object?> toJson();
}

final class VideoExportConfiguration extends ExportConfiguration {
  const VideoExportConfiguration({
    required this.container,
    required this.resolution,
    required this.frameRate,
  });

  final VideoContainer container;
  final QualityOption resolution;
  final QualityOption frameRate;

  @override
  ExportKind get kind => ExportKind.video;

  @override
  String get summary =>
      'Video ${container.displayName} · ${resolution.label} · ${frameRate.fps} fps';

  @override
  String fileNameFor(String title) {
    final base = sanitizeFileBaseName(title);
    final height = resolution.height ?? resolution.label;
    return '${base}_${height}p_${frameRate.fps}fps.${container.extension}';
  }

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'video',
    'container': container.name,
    'resolution': resolution.id,
    'width': resolution.width,
    'height': resolution.height,
    'fps': frameRate.fps,
  };
}

final class Mp3ExportConfiguration extends ExportConfiguration {
  const Mp3ExportConfiguration({required this.bitrateKbps});

  final int bitrateKbps;

  @override
  ExportKind get kind => ExportKind.audioMp3;

  @override
  String get summary => 'Audio MP3 · $bitrateKbps kbps';

  @override
  String fileNameFor(String title) =>
      '${sanitizeFileBaseName(title)}_${bitrateKbps}kbps.mp3';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'audio_mp3',
    'format': 'mp3',
    'bitrate_kbps': bitrateKbps,
  };
}

/// Convierte un título arbitrario en una base de nombre de archivo segura.
String sanitizeFileBaseName(String title) {
  const replacements = <String, String>{
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c',
  };
  var normalized = title.toLowerCase();
  replacements.forEach((from, to) => normalized = normalized.replaceAll(from, to));
  normalized = normalized
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (normalized.isEmpty) return 'open_mux_salida';
  if (normalized.length > 80) {
    normalized = normalized.substring(0, 80).replaceAll(RegExp(r'_+$'), '');
  }
  return normalized;
}
