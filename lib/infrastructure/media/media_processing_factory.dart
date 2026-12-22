import 'package:http/http.dart' as http;

import '../../core/app_config.dart';
import '../../domain/repositories/media_processing_backend.dart';
import 'demo_media_processing_backend.dart';
import 'http_worker_media_processing_backend.dart';

/// Crea el backend multimedia según la configuración de compilación.
///
/// - Con `OPEN_MUX_WORKER_URL` válido se usa el worker HTTP externo.
/// - En caso contrario se usa el simulador local de demostración.
MediaProcessingBackend createMediaProcessingBackend(
  AppConfig config, {
  http.Client? client,
}) {
  if (config.hasValidWorkerUrl) {
    return HttpWorkerMediaProcessingBackend(
      baseUri: Uri.parse(config.workerBaseUrl.trim()),
      client: client,
    );
  }
  return DemoMediaProcessingBackend();
}
