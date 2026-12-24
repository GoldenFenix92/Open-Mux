/// Configuración de compilación de Open Mux.
///
/// Todos los valores son opcionales y configurables en tiempo de ejecución
/// desde Ajustes. No se incluyen claves, tokens ni URLs de servicios de
/// terceros: cualquier backend debe ser autohospedado por el usuario.
class AppConfig {
  const AppConfig({
    this.workerBaseUrl = '',
    this.workerToken = '',
    this.cobaltBaseUrl = '',
    this.cobaltToken = '',
    this.omniRouteBaseUrl = '',
    this.omniRouteToken = '',
    this.engineMode = 'auto',
    this.clipboardAutoDetect = true,
    this.notificationsEnabled = true,
    this.fallbackEnabled = true,
  });

  /// URL base del worker externo de extracción/transcodificación.
  final String workerBaseUrl;
  final String workerToken;

  /// URL base de una instancia autohospedada de Cobalt.
  final String cobaltBaseUrl;
  final String cobaltToken;

  /// URL base de la API de OmniRoute.
  final String omniRouteBaseUrl;
  final String omniRouteToken;

  /// Modo inicial del motor: `auto`, `local`, `worker`, `cobalt` u `omniroute`.
  final String engineMode;
  final bool clipboardAutoDetect;
  final bool notificationsEnabled;
  final bool fallbackEnabled;

  bool get hasWorker => workerBaseUrl.trim().isNotEmpty;

  bool get hasValidWorkerUrl {
    if (!hasWorker) return false;
    final uri = Uri.tryParse(workerBaseUrl.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool get hasOmniRoute => omniRouteBaseUrl.trim().isNotEmpty;

  bool get hasValidOmniRouteUrl {
    if (!hasOmniRoute) return false;
    final uri = Uri.tryParse(omniRouteBaseUrl.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  factory AppConfig.fromEnvironment() {
    const workerUrl = String.fromEnvironment('OPEN_MUX_WORKER_URL');
    const workerToken = String.fromEnvironment('OPEN_MUX_WORKER_TOKEN');
    const cobaltUrl = String.fromEnvironment('OPEN_MUX_COBALT_URL');
    const cobaltToken = String.fromEnvironment('OPEN_MUX_COBALT_TOKEN');
    const omniRouteUrl = String.fromEnvironment('OPEN_MUX_OMNIROUTE_URL');
    const omniRouteToken = String.fromEnvironment('OPEN_MUX_OMNIROUTE_TOKEN');
    const engineMode = String.fromEnvironment(
      'OPEN_MUX_ENGINE_MODE',
      defaultValue: 'auto',
    );
    const clipboardAutoDetect = bool.fromEnvironment(
      'OPEN_MUX_CLIPBOARD_DETECT',
      defaultValue: true,
    );
    const notificationsEnabled = bool.fromEnvironment(
      'OPEN_MUX_NOTIFICATIONS',
      defaultValue: true,
    );
    const fallbackEnabled = bool.fromEnvironment(
      'OPEN_MUX_FALLBACK',
      defaultValue: true,
    );
    return const AppConfig(
      workerBaseUrl: workerUrl,
      workerToken: workerToken,
      cobaltBaseUrl: cobaltUrl,
      cobaltToken: cobaltToken,
      omniRouteBaseUrl: omniRouteUrl,
      omniRouteToken: omniRouteToken,
      engineMode: engineMode,
      clipboardAutoDetect: clipboardAutoDetect,
      notificationsEnabled: notificationsEnabled,
      fallbackEnabled: fallbackEnabled,
    );
  }
}
