import '../entities/media_metadata.dart';
import '../entities/processing_request.dart';
import '../entities/processing_task.dart';

/// Eventos emitidos por un backend mientras procesa una tarea.
sealed class ProcessingEvent {
  const ProcessingEvent();
}

/// Progreso intermedio: actualiza estado, porcentaje y mensaje.
final class ProcessingProgress extends ProcessingEvent {
  const ProcessingProgress({
    required this.progress,
    required this.message,
    this.status,
  });

  /// Avance normalizado entre 0.0 y 1.0.
  final double progress;
  final String message;

  /// Estado del ciclo de vida a aplicar; si es `null`, se conserva el actual.
  final ProcessingTaskStatus? status;
}

/// La tarea terminó correctamente y produce una ubicación de salida.
final class ProcessingCompleted extends ProcessingEvent {
  const ProcessingCompleted({required this.outputLocation});

  final String outputLocation;
}

/// La tarea falló; [message] debe ser legible para el usuario.
final class ProcessingFailed extends ProcessingEvent {
  const ProcessingFailed({required this.message, this.code});

  final String message;
  final String? code;
}

/// La tarea fue cancelada en el backend (por ejemplo, desde el worker).
final class ProcessingCancelled extends ProcessingEvent {
  const ProcessingCancelled([this.message = 'Tarea cancelada.']);

  final String message;
}

/// Contrato de la capa de infraestructura multimedia.
///
/// Implementaciones previstas:
/// - `DemoMediaProcessingBackend`: simulador local para desarrollo y pruebas.
/// - `HttpWorkerMediaProcessingBackend`: worker externo (yt-dlp/ffmpeg) vía REST.
/// - Futuras implementaciones nativas por plataforma (procesos en escritorio,
///   plugins/canales en móvil) que respeten este mismo contrato.
abstract interface class MediaProcessingBackend {
  /// Nombre visible del backend activo.
  String get name;

  /// `true` si el backend solo simula el procesamiento.
  bool get isDemo;

  /// Valida y obtiene metadatos básicos de un enlace.
  Future<MediaMetadata> inspect(Uri source);

  /// Inicia el procesamiento y emite eventos de progreso hasta completar o fallar.
  Stream<ProcessingEvent> process(ProcessingRequest request);

  /// Solicita cancelar una tarea en curso. Debe ser idempotente.
  Future<void> cancel(String taskId);

  /// Libera recursos del backend.
  Future<void> dispose();
}
