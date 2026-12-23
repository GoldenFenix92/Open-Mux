import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/errors/engine_exception.dart';
import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/process/process_runner.dart';

/// Motor local no disponible (Web o entornos sin procesos nativos).
class UnavailableLocalMediaEngineAdapter implements MediaEngineAdapter {
  const UnavailableLocalMediaEngineAdapter();

  @override
  String get id => 'local';

  @override
  String get name => 'Motor local (no disponible en este entorno)';

  @override
  MediaEngineKind get kind => MediaEngineKind.local;

  @override
  bool get isDemo => false;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
    supportsInspection: false,
    supportsProcessing: false,
    supportsCancellation: false,
    runsLocally: false,
  );

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    throw const EngineException(
      'El motor local (yt-dlp + FFmpeg) solo está disponible en la app de escritorio. En Web configura un worker HTTP o Cobalt.',
      code: 'local_unavailable',
    );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    yield const ProcessingFailed(
      message:
          'El motor local solo está disponible en la app de escritorio. Configura un worker HTTP o Cobalt en Ajustes.',
      code: 'local_unavailable',
    );
  }

  @override
  Future<void> cancel(String taskId) async {}

  @override
  Future<void> dispose() async {}
}

MediaEngineAdapter createLocalMediaEngine({
  required ProcessRunner processRunner,
  required DownloadGateway downloadGateway,
  Future<String> Function(String executable)? executableResolver,
}) => const UnavailableLocalMediaEngineAdapter();
