import './export_config.dart';

/// Petición completa que recibe un motor para procesar un contenido.
class ProcessingRequest {
  const ProcessingRequest({
    required this.taskId,
    required this.sourceUrl,
    required this.title,
    required this.export,
    this.durationSeconds,
  });

  final String taskId;
  final String sourceUrl;
  final String title;
  final ExportConfiguration export;

  /// Duración conocida del contenido (si se inspeccionó antes), usada para
  /// calcular el progreso de FFmpeg.
  final double? durationSeconds;

  Map<String, Object?> toJson() => <String, Object?>{
    'task_id': taskId,
    'url': sourceUrl,
    'title': title,
    'duration_seconds': durationSeconds,
    'export': export.toJson(),
    'output_filename': export.fileNameFor(title),
  };
}
