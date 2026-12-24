import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/process/process_runner.dart';
import '../../domain/engines/media_engine_adapter.dart';

import 'local_media_engine_adapter_stub.dart'
    if (dart.library.io) 'local_media_engine_adapter_io.dart'
    as implementation;

MediaEngineAdapter createLocalMediaEngine({
  required ProcessRunner processRunner,
  required DownloadGateway downloadGateway,
  Future<String> Function(String executable)? executableResolver,
}) => implementation.createLocalMediaEngine(
  processRunner: processRunner,
  downloadGateway: downloadGateway,
  executableResolver: executableResolver,
);
