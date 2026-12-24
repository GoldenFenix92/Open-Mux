import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/errors/engine_exception.dart';

/// Cadena de motores con reintento ordenado.
///
/// - [inspect] prueba cada motor en orden hasta que uno responda.
/// - [process] ejecuta el primero; si falla (evento `ProcessingFailed`, error
///   o cierre inesperado) pasa al siguiente. Un `ProcessingCancelled` detiene
///   la cadena sin fallback.
class FallbackMediaEngineAdapter implements MediaEngineAdapter {
  FallbackMediaEngineAdapter(List<MediaEngineAdapter> engines)
    : engines = List<MediaEngineAdapter>.unmodifiable(engines) {
    if (engines.isEmpty) {
      throw ArgumentError.value(
        engines,
        'engines',
        'Debe haber al menos un motor.',
      );
    }
  }

  final List<MediaEngineAdapter> engines;

  @override
  String get id => 'fallback';

  @override
  String get name => engines.length == 1
      ? engines.first.name
      : '${engines.first.name} + fallback (${engines.length} motores)';

  @override
  MediaEngineKind get kind =>
      engines.length == 1 ? engines.first.kind : MediaEngineKind.fallback;

  @override
  EngineCapabilities get capabilities => EngineCapabilities(
    supportsInspection: engines.any(
      (engine) => engine.capabilities.supportsInspection,
    ),
    supportsProcessing: engines.any(
      (engine) => engine.capabilities.supportsProcessing,
    ),
    supportsCancellation: engines.any(
      (engine) => engine.capabilities.supportsCancellation,
    ),
    supportsDependencyUpdate: engines.any(
      (engine) => engine.capabilities.supportsDependencyUpdate,
    ),
    runsLocally: engines.any((engine) => engine.capabilities.runsLocally),
  );

  /// Etiqueta compacta de la cadena para ajustes/diagnóstico.
  String get chainDescription =>
      engines.map((engine) => engine.name).join(' → ');

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    final failures = <String>[];
    for (final engine in engines) {
      try {
        return await engine.inspect(source);
      } catch (error) {
        failures.add(
          '${engine.name}: ${error is EngineException ? error.message : error}',
        );
      }
    }
    throw EngineException(
      'Ningún motor pudo inspeccionar el enlace. ${failures.join(' | ')}',
      code: 'fallback_inspect_failed',
    );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    final failures = <String>[];
    for (var index = 0; index < engines.length; index++) {
      final engine = engines[index];
      var engineFailed = false;
      try {
        await for (final event in engine.process(request)) {
          switch (event) {
            case ProcessingFailed(:final message):
              failures.add('${engine.name}: $message');
              engineFailed = true;
            case ProcessingCancelled():
              yield event;
              return;
            case ProcessingCompleted():
              yield event;
              return;
            case ProcessingProgress():
              yield event;
          }
          if (engineFailed) break;
        }
      } catch (error) {
        failures.add(
          '${engine.name}: ${error is EngineException ? error.message : error}',
        );
        engineFailed = true;
      }

      if (!engineFailed) {
        failures.add('${engine.name}: finalizó sin completar la tarea');
      }
      if (index == engines.length - 1) {
        yield ProcessingFailed(
          message: failures.length == 1
              ? failures.first
              : 'Ningún motor pudo completar la tarea. ${failures.join(' | ')}',
          code: 'fallback_all_failed',
        );
        return;
      }
    }
  }

  @override
  Future<void> cancel(String taskId) async {
    for (final engine in engines) {
      try {
        await engine.cancel(taskId);
      } catch (_) {
        // La cancelación continúa en los demás motores.
      }
    }
  }

  @override
  Future<void> dispose() async {
    for (final engine in engines) {
      try {
        await engine.dispose();
      } catch (_) {
        // Un motor no debe impedir liberar los demás.
      }
    }
  }
}
