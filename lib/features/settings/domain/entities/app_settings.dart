import '../../../../core/config/app_config.dart';

/// Motores de extracción/procesamiento disponibles en Open Mux.
enum MediaEngineMode {
  auto,
  demo,
  local,
  worker,
  cobalt,
  omniroute;

  static MediaEngineMode fromId(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    for (final mode in MediaEngineMode.values) {
      if (mode.name == value) return mode;
    }
    return MediaEngineMode.auto;
  }
}

extension MediaEngineModeX on MediaEngineMode {
  String get label => switch (this) {
    MediaEngineMode.auto => 'Automático (recomendado)',
    MediaEngineMode.demo => 'Demo local (simulación)',
    MediaEngineMode.local => 'Local (yt-dlp + FFmpeg)',
    MediaEngineMode.worker => 'Worker HTTP autohospedado',
    MediaEngineMode.cobalt => 'Cobalt autohospedado',
    MediaEngineMode.omniroute => 'OmniRoute API',
  };

  String get description => switch (this) {
    MediaEngineMode.auto =>
      'En escritorio usa el motor local si está disponible y, si falla, continúa con el worker/Cobalt configurados. En Web usa el worker o Cobalt y, como último recurso, la demo.',
    MediaEngineMode.demo =>
      'Simula la inspección y el progreso sin descargar ni transcodificar. Útil para probar la interfaz.',
    MediaEngineMode.local =>
      'Ejecuta yt-dlp, FFmpeg y, si está instalado, Deno directamente en este equipo (solo escritorio).',
    MediaEngineMode.worker =>
      'Envía las tareas a un worker autohospedado con yt-dlp + FFmpeg (compatible con Web y móvil).',
    MediaEngineMode.cobalt =>
      'Usa una instancia autohospedada de Cobalt como pasarela de descarga. No ofrece inspección nativa de metadatos.',
    MediaEngineMode.omniroute =>
      'Envía las tareas a una instancia compatible con la API /v1 de OmniRoute.',
  };
}

/// Preferencias persistentes del usuario. No contiene secretos hardcodeados:
/// las URLs y tokens se guardan localmente en el dispositivo del usuario.
class AppSettings {
  const AppSettings({
    this.engineMode = MediaEngineMode.auto,
    this.workerBaseUrl = '',
    this.workerToken = '',
    this.cobaltBaseUrl = '',
    this.cobaltToken = '',
    this.omniRouteBaseUrl = '',
    this.omniRouteToken = '',
    this.fallbackEnabled = true,
    this.notificationsEnabled = true,
    this.clipboardAutoDetect = true,
  });

  final MediaEngineMode engineMode;
  final String workerBaseUrl;
  final String workerToken;
  final String cobaltBaseUrl;
  final String cobaltToken;
  final String omniRouteBaseUrl;
  final String omniRouteToken;

  /// Si el primer motor falla, intenta el siguiente de la cadena.
  final bool fallbackEnabled;
  final bool notificationsEnabled;

  /// Detecta automáticamente enlaces http(s) en el portapapeles.
  final bool clipboardAutoDetect;

  AppSettings copyWith({
    MediaEngineMode? engineMode,
    String? workerBaseUrl,
    String? workerToken,
    String? cobaltBaseUrl,
    String? cobaltToken,
    String? omniRouteBaseUrl,
    String? omniRouteToken,
    bool? fallbackEnabled,
    bool? notificationsEnabled,
    bool? clipboardAutoDetect,
  }) {
    return AppSettings(
      engineMode: engineMode ?? this.engineMode,
      workerBaseUrl: workerBaseUrl ?? this.workerBaseUrl,
      workerToken: workerToken ?? this.workerToken,
      cobaltBaseUrl: cobaltBaseUrl ?? this.cobaltBaseUrl,
      cobaltToken: cobaltToken ?? this.cobaltToken,
      omniRouteBaseUrl: omniRouteBaseUrl ?? this.omniRouteBaseUrl,
      omniRouteToken: omniRouteToken ?? this.omniRouteToken,
      fallbackEnabled: fallbackEnabled ?? this.fallbackEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      clipboardAutoDetect: clipboardAutoDetect ?? this.clipboardAutoDetect,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'engine_mode': engineMode.name,
    'worker_base_url': workerBaseUrl,
    'worker_token': workerToken,
    'cobalt_base_url': cobaltBaseUrl,
    'cobalt_token': cobaltToken,
    'omniroute_base_url': omniRouteBaseUrl,
    'omniroute_token': omniRouteToken,
    'fallback_enabled': fallbackEnabled,
    'notifications_enabled': notificationsEnabled,
    'clipboard_auto_detect': clipboardAutoDetect,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      engineMode: MediaEngineMode.fromId(json['engine_mode'] as String?),
      workerBaseUrl: (json['worker_base_url'] as String? ?? '').trim(),
      workerToken: (json['worker_token'] as String? ?? '').trim(),
      cobaltBaseUrl: (json['cobalt_base_url'] as String? ?? '').trim(),
      cobaltToken: (json['cobalt_token'] as String? ?? '').trim(),
      omniRouteBaseUrl: (json['omniroute_base_url'] as String? ?? '').trim(),
      omniRouteToken: (json['omniroute_token'] as String? ?? '').trim(),
      fallbackEnabled: json['fallback_enabled'] as bool? ?? true,
      notificationsEnabled: json['notifications_enabled'] as bool? ?? true,
      clipboardAutoDetect: json['clipboard_auto_detect'] as bool? ?? true,
    );
  }

  factory AppSettings.fromConfig(AppConfig config) {
    return AppSettings(
      engineMode: MediaEngineMode.fromId(config.engineMode),
      workerBaseUrl: config.workerBaseUrl.trim(),
      workerToken: config.workerToken.trim(),
      cobaltBaseUrl: config.cobaltBaseUrl.trim(),
      cobaltToken: config.cobaltToken.trim(),
      omniRouteBaseUrl: config.omniRouteBaseUrl.trim(),
      omniRouteToken: config.omniRouteToken.trim(),
      fallbackEnabled: config.fallbackEnabled,
      notificationsEnabled: config.notificationsEnabled,
      clipboardAutoDetect: config.clipboardAutoDetect,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppSettings &&
        other.engineMode == engineMode &&
        other.workerBaseUrl == workerBaseUrl &&
        other.workerToken == workerToken &&
        other.cobaltBaseUrl == cobaltBaseUrl &&
        other.cobaltToken == cobaltToken &&
        other.omniRouteBaseUrl == omniRouteBaseUrl &&
        other.omniRouteToken == omniRouteToken &&
        other.fallbackEnabled == fallbackEnabled &&
        other.notificationsEnabled == notificationsEnabled &&
        other.clipboardAutoDetect == clipboardAutoDetect;
  }

  @override
  int get hashCode => Object.hash(
    engineMode,
    workerBaseUrl,
    workerToken,
    cobaltBaseUrl,
    cobaltToken,
    omniRouteBaseUrl,
    omniRouteToken,
    fallbackEnabled,
    notificationsEnabled,
    clipboardAutoDetect,
  );
}
