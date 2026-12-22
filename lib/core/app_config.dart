/// Configuración de compilación de Open Mux.
class AppConfig {
  const AppConfig({this.workerBaseUrl = ''});

  /// URL base del worker externo de extracción/transcodificación.
  ///
  /// Se define con `--dart-define=OPEN_MUX_WORKER_URL=https://...`.
  /// Si está vacía, la aplicación usa el backend de demostración local.
  final String workerBaseUrl;

  bool get hasWorker => workerBaseUrl.trim().isNotEmpty;

  bool get hasValidWorkerUrl {
    if (!hasWorker) return false;
    final uri = Uri.tryParse(workerBaseUrl.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  factory AppConfig.fromEnvironment() {
    const workerUrl = String.fromEnvironment('OPEN_MUX_WORKER_URL');
    return const AppConfig(workerBaseUrl: workerUrl);
  }
}
