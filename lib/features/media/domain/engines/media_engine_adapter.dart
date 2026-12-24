import '../entities/media_metadata.dart';
import '../entities/processing_request.dart';
import '../entities/processing_task.dart';

/// Eventos emitidos por un motor mientras procesa una tarea.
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

/// La tarea fue cancelada en el motor (por ejemplo, desde el worker).
final class ProcessingCancelled extends ProcessingEvent {
  const ProcessingCancelled([this.message = 'Tarea cancelada.']);

  final String message;
}

/// Tipo de motor para mostrar iconografía y resúmenes en la interfaz.
enum MediaEngineKind { unconfigured, local, worker, cobalt, fallback }

/// Capacidades declarativas de un motor.
class EngineCapabilities {
  const EngineCapabilities({
    this.supportsInspection = true,
    this.supportsProcessing = true,
    this.supportsCancellation = true,
    this.supportsDependencyUpdate = false,
    this.runsLocally = false,
  });

  final bool supportsInspection;
  final bool supportsProcessing;
  final bool supportsCancellation;
  final bool supportsDependencyUpdate;
  final bool runsLocally;
}

/// Contrato común de todos los motores de extracción/procesamiento.
///
/// Implementaciones:
/// - `LocalMediaEngineAdapter`: escritorio con yt-dlp + FFmpeg (+ Deno).
/// - `HttpWorkerMediaEngineAdapter`: worker autohospedado yt-dlp + FFmpeg.
/// - `CobaltMediaEngineAdapter`: instancia autohospedada de Cobalt.
/// - `OmniRouteMediaEngineAdapter`: API compatible con OmniRoute /v1.
/// - `FallbackMediaEngineAdapter`: cadena de motores con reintento ordenado.
/// - `UnconfiguredMediaEngineAdapter`: estado sin motor remoto configurado.
abstract interface class MediaEngineAdapter {
  /// Identificador corto y estable (`local`, `worker`, `cobalt`, `omniroute`).
  String get id;

  /// Nombre visible del motor activo.
  String get name;

  MediaEngineKind get kind;

  EngineCapabilities get capabilities;

  /// Valida y obtiene metadatos básicos de un enlace.
  Future<MediaMetadata> inspect(Uri source);

  /// Inicia el procesamiento y emite eventos de progreso hasta completar o fallar.
  Stream<ProcessingEvent> process(ProcessingRequest request);

  /// Solicita cancelar una tarea en curso. Debe ser idempotente.
  Future<void> cancel(String taskId);

  /// Libera recursos del motor.
  Future<void> dispose();
}
