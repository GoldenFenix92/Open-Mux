import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/process/process_runner.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../domain/engines/media_engine_adapter.dart';
import 'cobalt_media_engine_adapter.dart';
import 'demo_media_engine_adapter.dart';
import 'fallback_media_engine_adapter.dart';
import 'http_worker_media_engine_adapter.dart';
import 'local_media_engine_factory.dart';

/// Construye la cadena de motores según los ajustes del usuario.
///
/// Orden típico:
/// - `auto` en escritorio: local → worker (si hay URL) → Cobalt (si hay URL).
/// - `auto` en Web/móvil: worker → Cobalt.
/// - Un modo explícito usa ese motor y, si el fallback está activo, añade los
///   demás motores reales configurados.
///
/// La demo solo se usa cuando no hay ningún motor real disponible (por ejemplo
/// Web sin worker/Cobalt o el modo demo explícito). Nunca se usa como fallback
/// de una tarea real: fingir una descarga completada sin archivo confunde al
/// usuario y oculta el error real del motor.
class EngineCoordinator {
  EngineCoordinator({
    required AppConfig config,
    required ProcessRunner processRunner,
    required DownloadGateway downloadGateway,
    http.Client? httpClient,
    bool? isWeb,
    MediaEngineAdapter Function()? demoFactory,
    MediaEngineAdapter Function(Uri baseUri, String token)? workerFactory,
    MediaEngineAdapter Function(Uri baseUri, String token)? cobaltFactory,
  }) : _config = config,
       _processRunner = processRunner,
       _downloadGateway = downloadGateway,
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _isWeb = isWeb ?? kIsWeb,
       _demoFactory = demoFactory ?? DemoMediaEngineAdapter.new,
       _workerFactory = workerFactory ??
           ((uri, token) => HttpWorkerMediaEngineAdapter(
             baseUri: uri,
             client: httpClient,
             apiToken: token,
           )),
       _cobaltFactory = cobaltFactory ??
           ((uri, token) => CobaltMediaEngineAdapter(
             baseUri: uri,
             client: httpClient,
             apiToken: token,
           ));

  final AppConfig _config;
  final ProcessRunner _processRunner;
  final DownloadGateway _downloadGateway;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final bool _isWeb;
  final MediaEngineAdapter Function() _demoFactory;
  final MediaEngineAdapter Function(Uri baseUri, String token) _workerFactory;
  final MediaEngineAdapter Function(Uri baseUri, String token) _cobaltFactory;

  bool get isWeb => _isWeb;

  /// Motores por defecto derivados de la configuración de compilación.
  AppSettings get defaultSettings => AppSettings.fromConfig(_config);

  /// Construye el motor (simple o con cadena de fallback) para [settings].
  MediaEngineAdapter build(AppSettings settings) {
    final chain = <MediaEngineAdapter>[];
    final addedIds = <String>{};

    void add(MediaEngineAdapter? engine) {
      if (engine == null) return;
      if (addedIds.add(engine.id)) chain.add(engine);
    }

    MediaEngineAdapter? worker() {
      final uri = _validHttpUri(settings.workerBaseUrl);
      if (uri == null) return null;
      return _workerFactory(uri, settings.workerToken.trim());
    }

    MediaEngineAdapter? cobalt() {
      final uri = _validHttpUri(settings.cobaltBaseUrl);
      if (uri == null) return null;
      return _cobaltFactory(uri, settings.cobaltToken.trim());
    }

    MediaEngineAdapter local() => createLocalMediaEngine(
      processRunner: _processRunner,
      downloadGateway: _downloadGateway,
    );

    final mode = settings.engineMode;
    if (mode == MediaEngineMode.auto) {
      if (!_isWeb) add(local());
      add(worker());
      add(cobalt());
    } else {
      switch (mode) {
        case MediaEngineMode.demo:
          add(_demoFactory());
        case MediaEngineMode.local:
          add(local());
        case MediaEngineMode.worker:
          add(worker());
        case MediaEngineMode.cobalt:
          add(cobalt());
        case MediaEngineMode.auto:
          break;
      }
      if (settings.fallbackEnabled && mode != MediaEngineMode.demo) {
        if (mode != MediaEngineMode.worker) add(worker());
        if (mode != MediaEngineMode.cobalt) add(cobalt());
        if (mode != MediaEngineMode.local && !_isWeb) add(local());
      }
    }
    if (chain.isEmpty) {
      // Sin ningún motor real disponible (Web sin URLs o modo explícito sin
      // URL válida): se usa la demo como respaldo visible y marcado como demo.
      add(_demoFactory());
    }

    if (chain.length == 1) return chain.first;
    return FallbackMediaEngineAdapter(chain);
  }

  static Uri? _validHttpUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  Future<void> dispose() async {
    if (_ownsHttpClient) _httpClient.close();
  }
}
