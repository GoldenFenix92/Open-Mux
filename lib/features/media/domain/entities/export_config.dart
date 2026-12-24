import './media_orientation.dart';
import './output_catalog.dart';
import './quality_option.dart';

/// Tipo de salida que se solicitará al motor de procesamiento.
enum ExportKind {
  video,
  audio;

  /// Alias de compatibilidad para la exportación de audio MP3.
  static const ExportKind audioMp3 = ExportKind.audio;
}

extension ExportKindX on ExportKind {
  String get label => switch (this) {
    ExportKind.video => 'Video',
    ExportKind.audio => 'Audio',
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

  /// Reconstruye una configuración persistida o recibida por JSON.
  static ExportConfiguration fromJson(Map<String, dynamic> json) {
    final kind = (json['kind'] as String? ?? '').toLowerCase();
    if (kind == 'audio' ||
        kind == 'audio_mp3' ||
        kind == 'audio_m4a' ||
        kind == 'audio_opus') {
      final rawFormat = (json['format'] as String?)?.toLowerCase();
      final format = switch (rawFormat) {
        'm4a' => AudioFormat.m4a,
        'opus' => AudioFormat.opus,
        'mp3' => AudioFormat.mp3,
        _ => switch (kind) {
          'audio_m4a' => AudioFormat.m4a,
          'audio_opus' => AudioFormat.opus,
          _ => AudioFormat.mp3,
        },
      };
      final bitrate = (json['bitrate_kbps'] as num?)?.round() ?? 192;
      return AudioExportConfiguration(format: format, bitrateKbps: bitrate);
    }

    final container = _parseContainer(json['container'] as String?);
    final codec = _parseCodec(json['video_codec'] as String?, container);
    final height = (json['height'] as num?)?.round() ?? 720;
    final resolutionId =
        (json['resolution'] as String?)?.trim().isNotEmpty == true
        ? json['resolution'] as String
        : _resolutionIdForHeight(height);
    final resolution = OutputCatalog.resolutions.firstWhere(
      (option) => option.id == resolutionId,
      orElse: () => OutputCatalog.resolutions.firstWhere(
        (option) => option.height == height,
        orElse: () => OutputCatalog.resolutions[2],
      ),
    );
    final fps = (json['fps'] as num?)?.round() ?? 30;
    final frameRate = OutputCatalog.frameRates.firstWhere(
      (option) => option.fps == fps,
      orElse: () => OutputCatalog.frameRates.first,
    );
    final orientation = OutputOrientationX.fromId(
      json['orientation'] as String?,
    );
    return VideoExportConfiguration(
      container: container,
      codec: codec,
      resolution: resolution,
      frameRate: frameRate,
      orientation: orientation,
      sourceWidth: (json['source_width'] as num?)?.round(),
      sourceHeight: (json['source_height'] as num?)?.round(),
    );
  }

  static VideoContainer _parseContainer(String? raw) {
    final value = (raw ?? '').toLowerCase();
    return VideoContainer.values.firstWhere(
      (item) => item.name == value,
      orElse: () => VideoContainer.mp4,
    );
  }

  static VideoCodec _parseCodec(String? raw, VideoContainer container) {
    final value = (raw ?? '').toLowerCase();
    if (value.isNotEmpty) {
      for (final codec in VideoCodec.values) {
        if (codec.id == value) return codec;
      }
    }
    return container == VideoContainer.webm ? VideoCodec.vp9 : VideoCodec.h264;
  }

  static String _resolutionIdForHeight(int height) {
    for (final option in OutputCatalog.resolutions) {
      if (option.height == height) return option.id;
    }
    return OutputCatalog.id720p;
  }
}

final class VideoExportConfiguration extends ExportConfiguration {
  const VideoExportConfiguration({
    required this.container,
    required this.codec,
    required this.resolution,
    required this.frameRate,
    this.orientation = OutputOrientation.original,
    this.sourceWidth,
    this.sourceHeight,
  });

  final VideoContainer container;
  final VideoCodec codec;
  final QualityOption resolution;
  final QualityOption frameRate;

  /// Orientación de salida pedida (por defecto conserva la original).
  final OutputOrientation orientation;

  /// Dimensiones del video de origen detectadas al inspeccionar.
  final int? sourceWidth;
  final int? sourceHeight;

  DetectedOrientation get detectedOrientation =>
      detectMediaOrientation(sourceWidth, sourceHeight);

  /// `true` si el renderizado aplicará relleno (pad) para cambiar la
  /// proporción del lienzo.
  bool get appliesPadding {
    if (!orientation.isForced) return false;
    final target = orientation.forcedDetected;
    if (target == null) return false;
    if (sourceWidth == null || sourceHeight == null) return true;
    return detectedOrientation != target;
  }

  /// Explica la transformación de orientación aplicada al renderizar.
  String get orientationEffect => orientation.effectFor(detectedOrientation);

  @override
  ExportKind get kind => ExportKind.video;

  @override
  String get summary {
    final base =
        'Video ${container.displayName} · ${codec.displayName} · ${resolution.label} · ${frameRate.fps} fps';
    if (!orientation.isForced) return base;
    final transform = appliesPadding ? 'relleno (pad)' : 'sin relleno';
    return '$base · ${orientation.label} · $transform';
  }

  @override
  String fileNameFor(String title) {
    final base = sanitizeFileBaseName(title);
    final height = resolution.height ?? resolution.label;
    return '${base}_${height}p_${frameRate.fps}fps_${codec.id}.${container.extension}';
  }

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'video',
    'container': container.name,
    'video_codec': codec.id,
    'resolution': resolution.id,
    'width': resolution.width,
    'height': resolution.height,
    'fps': frameRate.fps,
    'orientation': orientation.id,
    'source_width': sourceWidth,
    'source_height': sourceHeight,
  };
}

final class AudioExportConfiguration extends ExportConfiguration {
  const AudioExportConfiguration({
    required this.format,
    required this.bitrateKbps,
  });

  final AudioFormat format;
  final int bitrateKbps;

  @override
  ExportKind get kind => ExportKind.audio;

  @override
  String get summary => 'Audio ${format.displayName} · $bitrateKbps kbps';

  @override
  String fileNameFor(String title) =>
      '${sanitizeFileBaseName(title)}_${bitrateKbps}kbps.${format.extension}';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'kind': 'audio',
    'format': format.id,
    'bitrate_kbps': bitrateKbps,
  };
}

/// Alias de compatibilidad para exportaciones MP3 explícitas.
typedef Mp3ExportConfiguration = AudioExportConfiguration;

/// Convierte un título arbitrario en una base de nombre de archivo segura.
String sanitizeFileBaseName(String title) {
  const replacements = <String, String>{
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
  };
  var normalized = title.toLowerCase();
  replacements.forEach(
    (from, to) => normalized = normalized.replaceAll(from, to),
  );
  normalized = normalized
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (normalized.isEmpty) return 'open_mux_salida';
  if (normalized.length > 80) {
    normalized = normalized.substring(0, 80).replaceAll(RegExp(r'_+$'), '');
  }
  return normalized;
}
