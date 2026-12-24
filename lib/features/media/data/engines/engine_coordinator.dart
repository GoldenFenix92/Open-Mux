import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/process/process_runner.dart';
import '../../../settings/data/dependency_installer_factory.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/entities/engine_strategy.dart';
import 'cobalt_media_engine_adapter.dart';
import 'demo_media_engine_adapter.dart';
import 'fallback_media_engine_adapter.dart';
import 'http_worker_media_engine_adapter.dart';
import 'omni_route_media_engine_adapter.dart';
import 'local_media_engine_factory.dart';

/// Construye la cadena de motores según los ajustes del usuario y la
/// plataforma.
///
/// Orden típico:
/// - `auto` en Web/móvil: worker → Cobalt (remoto primero, sin motor local).
/// - `auto` en escritorio con remoto configurado: worker → Cobalt → local.
/// - `auto` en escritorio sin remoto: local.
/// - Un modo explícito usa ese motor y, si el fallback está activo, añade los
///   demás motores reales configurados (terminal remoto primero, luego local).
///
/// En escritorio el motor local recibe un resolvedor de binarios instalados
/// bajo demanda en la carpeta de datos de la app; si faltan yt-dlp/FFmpeg, el
/// controlador de trabajo ofrece descargarlos explícitamente.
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
    bool isMobile = false,
    DependencyInstaller? dependencyInstaller,
    EngineStrategyPolicy strategyPolicy = const EngineStrategyPolicy(),
    MediaEngineAdapter Function()? demoFactory,
    MediaEngineAdapter Function(Uri baseUri, String token)? workerFactory,
    MediaEngineAdapter Function(Uri baseUri, String token)? cobaltFactory,
    MediaEngineAdapter Function(Uri baseUri, String token)? omniRouteFactory,
  }) : _config = config,
       _processRunner = processRunner,
       _downloadGateway = downloadGateway,
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _isWeb = isWeb ?? kIsWeb,
       _isMobile = isMobile,
       _strategyPolicy = strategyPolicy,
       _demoFactory = demoFactory ?? DemoMediaEngineAdapter.new {
    _workerFactory = workerFactory ??
        ((uri, token) => HttpWorkerMediaEngineAdapter(
          baseUri: uri,
          client: _httpClient,
          apiToken: token,
        ));
    _cobaltFactory = cobaltFactory ??
        ((uri, token) => CobaltMediaEngineAdapter(
          baseUri: uri,
          client: _httpClient,
          apiToken: token,
        ));
    _omniRouteFactory = omniRouteFactory ??
        ((uri, token) => OmniRouteMediaEngineAdapter(
          baseUri: uri,
          client: _httpClient,
          apiToken: token,
        ));
    _dependencyInstaller =
        dependencyInstaller ??
        createDependencyInstaller(
          processRunner: processRunner,
          httpClient: _httpClient,
        );
  }

  final AppConfig _config;
  final ProcessRunner _processRunner;
  final DownloadGateway _downloadGateway;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final bool _isWeb;
  final bool _isMobile;
  final EngineStrategyPolicy _strategyPolicy;
  late final DependencyInstaller _dependencyInstaller;
  final MediaEngineAdapter Function() _demoFactory;
  late final MediaEngineAdapter Function(Uri baseUri, String token)
  _workerFactory;
  late final MediaEngineAdapter Function(Uri baseUri, String token)
  _cobaltFactory;
  late final MediaEngineAdapter Function(Uri baseUri, String token)
  _omniRouteFactory;

  bool get isWeb => _isWeb;
  bool get isMobile => _isMobile;
  DependencyInstaller get dependencyInstaller => _dependencyInstaller;

  EnginePlatform get platform => _isWeb
      ? EnginePlatform.web
      : (_isMobile ? EnginePlatform.mobile : EnginePlatform.desktop);

  bool get canInstallDependencies =>
      platform == EnginePlatform.desktop && _dependencyInstaller.isSupported;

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

    MediaEngineAdapter? omniRoute() {
      final uri = _validHttpUri(settings.omniRouteBaseUrl);
      if (uri == null) return null;
      return _omniRouteFactory(uri, settings.omniRouteToken.trim());
    }

    MediaEngineAdapter? local() {
      if (platform == EnginePlatform.desktop) {
        return createLocalMediaEngine(
          processRunner: _processRunner,
          downloadGateway: _downloadGateway,
          executableResolver: _dependencyInstaller.resolveExecutable,
        );
      }
      if (platform == EnginePlatform.mobile) {
        // En móviles (Android/iOS) intentamos usar el motor local si las
        // dependencias están instaladas (binarios compilados para Android/ARM).
        return createLocalMediaEngine(
          processRunner: _processRunner,
          downloadGateway: _downloadGateway,
          executableResolver: _dependencyInstaller.resolveExecutable,
        );
      }
      return null;
    }

    final mode = settings.engineMode;
    if (mode == MediaEngineMode.auto) {
      final hasWorker = _validHttpUri(settings.workerBaseUrl) != null;
      final hasCobalt = _validHttpUri(settings.cobaltBaseUrl) != null;
      final hasOmniRoute = _validHttpUri(settings.omniRouteBaseUrl) != null;
      final plan = _strategyPolicy.plan(
        platform: platform,
        hasWorker: hasWorker,
        hasCobalt: hasCobalt,
        hasOmniRoute: hasOmniRoute,
        fallbackEnabled: settings.fallbackEnabled,
      );
      for (final id in plan.engineOrder) {
        switch (id) {
          case 'worker':
            add(worker());
          case 'cobalt':
            add(cobalt());
          case 'omniroute':
            add(omniRoute());
          case 'local':
            add(local());
        }
      }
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
        case MediaEngineMode.omniroute:
          add(omniRoute());
        case MediaEngineMode.auto:
          break;
      }
      if (settings.fallbackEnabled && mode != MediaEngineMode.demo) {
        if (mode != MediaEngineMode.worker) add(worker());
        if (mode != MediaEngineMode.cobalt) add(cobalt());
        if (mode != MediaEngineMode.omniroute) add(omniRoute());
        if (mode != MediaEngineMode.local) add(local());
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
