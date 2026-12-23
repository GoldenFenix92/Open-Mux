import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:open_mux/core/config/app_config.dart';
import 'package:open_mux/features/media/data/engines/engine_coordinator.dart';
import 'package:open_mux/features/media/data/engines/fallback_media_engine_adapter.dart';
import 'package:open_mux/features/settings/domain/entities/app_settings.dart';
import 'package:open_mux/platform/downloads/download_gateway_stub.dart';
import 'package:open_mux/platform/process/process_runner_io.dart';

EngineCoordinator _coordinator({bool isWeb = false, http.Client? client}) {
  return EngineCoordinator(
    config: const AppConfig(),
    processRunner: const IoProcessRunner(),
    downloadGateway: const UnsupportedDownloadGateway(),
    isWeb: isWeb,
    httpClient: client,
  );
}

List<String> _engineIds(EngineCoordinator coordinator, AppSettings settings) {
  final engine = coordinator.build(settings);
  return engine is FallbackMediaEngineAdapter
      ? engine.engines.map((item) => item.id).toList()
      : <String>[engine.id];
}

void main() {
  test('auto en escritorio usa el motor local sin demo de respaldo', () {
    final coordinator = _coordinator();
    final ids = _engineIds(coordinator, const AppSettings());
    expect(ids, <String>['local']);
  });

  test('auto en escritorio encadena local y worker sin incluir demo', () {
    final client = http.Client();
    final coordinator = _coordinator(client: client);
    final ids = _engineIds(
      coordinator,
      const AppSettings(workerBaseUrl: 'https://worker.example.com'),
    );
    expect(ids, <String>['local', 'worker']);
    expect(ids, isNot(contains('demo')));
    coordinator.dispose();
    client.close();
  });

  test('auto en Web sin URLs usa demo (único motor disponible)', () {
    final coordinator = _coordinator(isWeb: true);
    final ids = _engineIds(coordinator, const AppSettings());
    expect(ids, <String>['demo']);
  });

  test('modo local explícito con fallback no añade demo', () {
    final coordinator = _coordinator();
    final ids = _engineIds(
      coordinator,
      const AppSettings(
        engineMode: MediaEngineMode.local,
        fallbackEnabled: true,
      ),
    );
    expect(ids, <String>['local']);
  });

  test('modo demo explícito usa solo la demo', () {
    final coordinator = _coordinator();
    final ids = _engineIds(
      coordinator,
      const AppSettings(engineMode: MediaEngineMode.demo),
    );
    expect(ids, <String>['demo']);
  });
}
