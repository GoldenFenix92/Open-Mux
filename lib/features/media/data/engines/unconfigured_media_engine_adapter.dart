import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/errors/engine_exception.dart';

/// Adaptador marcador cuando la plataforma actual (p. ej. Web, Android o iOS)
/// aún no tiene configurado un motor remoto (Worker HTTP, Cobalt u OmniRoute).
class UnconfiguredMediaEngineAdapter implements MediaEngineAdapter {
  const UnconfiguredMediaEngineAdapter();

  static const String setupMessage =
      'No hay ningún motor remoto configurado. Abre Ajustes para indicar la URL '
      'de tu Worker HTTP, Cobalt u OmniRoute y habilitar descargas reales.';

  @override
  String get id => 'unconfigured';

  @override
  String get name => 'Sin motor configurado';

  @override
  MediaEngineKind get kind => MediaEngineKind.unconfigured;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
    supportsInspection: false,
    supportsProcessing: false,
    supportsCancellation: false,
    supportsDependencyUpdate: false,
    runsLocally: false,
  );

  @override
  Future<MediaMetadata> inspect(Uri source) {
    throw const EngineException(setupMessage, code: 'engine_unconfigured');
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    yield const ProcessingFailed(
      message: setupMessage,
      code: 'engine_unconfigured',
    );
  }

  @override
  Future<void> cancel(String taskId) async {}

  @override
  Future<void> dispose() async {}
}
