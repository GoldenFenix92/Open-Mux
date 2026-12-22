import 'export_config.dart';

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

/// Instantánea inmutable de una tarea mostrada en la interfaz.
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

  int get progressPercent => (progress.clamp(0.0, 1.0) * 100).round();

  ProcessingTask copyWith({
    ProcessingTaskStatus? status,
    double? progress,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
    String? outputLocation,
    DateTime? updatedAt,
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
      outputLocation: outputLocation ?? this.outputLocation,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDemo: isDemo,
    );
  }
}
