import './export_config.dart';

/// Petición completa que recibe un motor para procesar un contenido.
class ProcessingRequest {
  const ProcessingRequest({
    required this.taskId,
    required this.sourceUrl,
    required this.title,
    required this.export,
    this.durationSeconds,
    this.outputPath,
    this.outputFileName,
  });

  final String taskId;
  final String sourceUrl;
  final String title;
  final ExportConfiguration export;

  /// Duración conocida del contenido (si se inspeccionó antes), usada para
  /// calcular el progreso de FFmpeg.
  final double? durationSeconds;

  /// Ruta absoluta elegida por el usuario para el archivo final. Solo la usa
  /// el motor local; los motores remotos reciben [outputFileName].
  final String? outputPath;

  /// Nombre de archivo elegido por el usuario; si es `null` se deriva del
  /// título y de la configuración de exportación.
  final String? outputFileName;

  String get resolvedFileName =>
      (outputFileName != null && outputFileName!.trim().isNotEmpty)
      ? outputFileName!.trim()
      : export.fileNameFor(title);

  Map<String, Object?> toJson() => <String, Object?>{
    'task_id': taskId,
    'url': sourceUrl,
    'title': title,
    'duration_seconds': durationSeconds,
    'export': export.toJson(),
    'output_filename': resolvedFileName,
  };
}
