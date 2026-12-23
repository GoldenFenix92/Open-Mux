import './export_config.dart';
import './quality_option.dart';

/// Ciclo de vida de una tarea de descarga/procesamiento.
enum ProcessingTaskStatus {
  queued,
  analyzing,
  processing,
  completed,
  failed,
  cancelled,
}

extension ProcessingTaskStatusX on ProcessingTaskStatus {
  String get label => switch (this) {
    ProcessingTaskStatus.queued => 'En cola',
    ProcessingTaskStatus.analyzing => 'Analizando',
    ProcessingTaskStatus.processing => 'Procesando',
    ProcessingTaskStatus.completed => 'Completada',
    ProcessingTaskStatus.failed => 'Fallida',
    ProcessingTaskStatus.cancelled => 'Cancelada',
  };

  bool get isTerminal =>
      this == ProcessingTaskStatus.completed ||
      this == ProcessingTaskStatus.failed ||
      this == ProcessingTaskStatus.cancelled;

  bool get isActive => !isTerminal;

  bool get canRetry =>
      this == ProcessingTaskStatus.failed ||
      this == ProcessingTaskStatus.cancelled;

  /// Transiciones permitidas del ciclo de vida.
  ///
  /// Repetir el mismo estado activo es válido (por ejemplo, varios eventos de
  /// progreso en `processing`); un estado terminal nunca admite transiciones.
  bool canTransitionTo(ProcessingTaskStatus next) {
    if (isTerminal) return false;
    if (this == next) return true;
    return switch (this) {
      ProcessingTaskStatus.queued =>
        next == ProcessingTaskStatus.analyzing ||
            next == ProcessingTaskStatus.failed ||
            next == ProcessingTaskStatus.cancelled,
      ProcessingTaskStatus.analyzing =>
        next == ProcessingTaskStatus.processing ||
            next == ProcessingTaskStatus.completed ||
            next == ProcessingTaskStatus.failed ||
            next == ProcessingTaskStatus.cancelled,
      ProcessingTaskStatus.processing =>
        next == ProcessingTaskStatus.completed ||
            next == ProcessingTaskStatus.failed ||
            next == ProcessingTaskStatus.cancelled,
      ProcessingTaskStatus.completed ||
      ProcessingTaskStatus.failed ||
      ProcessingTaskStatus.cancelled => false,
    };
  }
}

/// Instantánea inmutable de una tarea mostrada en la interfaz y persistida.
class ProcessingTask {
  const ProcessingTask({
    required this.id,
    required this.sourceUrl,
    required this.title,
    required this.export,
    required this.status,
    required this.progress,
    required this.statusMessage,
    required this.createdAt,
    this.updatedAt,
    this.errorMessage,
    this.outputLocation,
    this.isDemo = false,
    this.engineName,
    this.durationSeconds,
    this.outputPath,
    this.outputFileName,
  });

  final String id;
  final String sourceUrl;
  final String title;
  final ExportConfiguration export;
  final ProcessingTaskStatus status;

  /// Avance normalizado entre 0.0 y 1.0.
  final double progress;
  final String statusMessage;
  final String? errorMessage;
  final String? outputLocation;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isDemo;
  final String? engineName;
  final double? durationSeconds;

  /// Ruta absoluta elegida por el usuario (motor local).
  final String? outputPath;

  /// Nombre de archivo elegido por el usuario.
  final String? outputFileName;

  int get progressPercent => (progress.clamp(0.0, 1.0) * 100).round();

  ProcessingTask copyWith({
    ProcessingTaskStatus? status,
    double? progress,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
    String? outputLocation,
    bool clearOutput = false,
    DateTime? updatedAt,
    bool? isDemo,
    String? engineName,
  }) {
    return ProcessingTask(
      id: id,
      sourceUrl: sourceUrl,
      title: title,
      export: export,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      outputLocation: clearOutput ? null : (outputLocation ?? this.outputLocation),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDemo: isDemo ?? this.isDemo,
      engineName: engineName ?? this.engineName,
      durationSeconds: durationSeconds,
      outputPath: outputPath,
      outputFileName: outputFileName,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'source_url': sourceUrl,
    'title': title,
    'export': export.toJson(),
    'status': status.name,
    'progress': progress,
    'status_message': statusMessage,
    'error_message': errorMessage,
    'output_location': outputLocation,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
    'is_demo': isDemo,
    'engine_name': engineName,
    'duration_seconds': durationSeconds,
    'output_path': outputPath,
    'output_file_name': outputFileName,
  };

  factory ProcessingTask.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] as String? ?? '').toLowerCase();
    final status = ProcessingTaskStatus.values.firstWhere(
      (item) => item.name == rawStatus,
      orElse: () => ProcessingTaskStatus.failed,
    );
    final rawExport = json['export'];
    final export = rawExport is Map
        ? ExportConfiguration.fromJson(Map<String, dynamic>.from(rawExport))
        : const AudioExportConfiguration(
            format: AudioFormat.mp3,
            bitrateKbps: 192,
          );
    return ProcessingTask(
      id: json['id'] as String? ?? 'task-${DateTime.now().microsecondsSinceEpoch}',
      sourceUrl: json['source_url'] as String? ?? '',
      title: json['title'] as String? ?? 'Contenido sin título',
      export: export,
      status: status,
      progress: (json['progress'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.0,
      statusMessage: json['status_message'] as String? ?? status.label,
      errorMessage: json['error_message'] as String?,
      outputLocation: json['output_location'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? ''),
      isDemo: json['is_demo'] == true,
      engineName: json['engine_name'] as String?,
      durationSeconds: (json['duration_seconds'] as num?)?.toDouble(),
      outputPath: json['output_path'] as String?,
      outputFileName: json['output_file_name'] as String?,
    );
  }
}
