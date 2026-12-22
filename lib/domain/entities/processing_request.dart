import 'export_config.dart';

/// Petición completa que recibe el backend para procesar un contenido.
class ProcessingRequest {
  const ProcessingRequest({
    required this.taskId,
    required this.sourceUrl,
    required this.title,
    required this.export,
  });

  final String taskId;
  final String sourceUrl;
  final String title;
  final ExportConfiguration export;

  Map<String, Object?> toJson() => <String, Object?>{
    'task_id': taskId,
    'url': sourceUrl,
    'title': title,
    'export': export.toJson(),
    'output_filename': export.fileNameFor(title),
  };
}
