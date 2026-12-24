/// Estado de una dependencia externa del motor local.
enum DependencyAvailability { available, missing, unavailableOnPlatform }

class DependencyStatus {
  const DependencyStatus({
    required this.id,
    required this.displayName,
    required this.executable,
    required this.availability,
    this.version,
    this.detail,
    this.required = true,
    this.canUpdate = false,
  });

  final String id;
  final String displayName;
  final String executable;
  final DependencyAvailability availability;
  final String? version;
  final String? detail;
  final bool required;

  /// Si el motor puede actualizar esta dependencia desde la app.
  final bool canUpdate;

  bool get isAvailable => availability == DependencyAvailability.available;

  String get statusLabel => switch (availability) {
    DependencyAvailability.available => 'Disponible',
    DependencyAvailability.missing => 'No encontrada',
    DependencyAvailability.unavailableOnPlatform =>
      'No aplica en esta plataforma',
  };
}

/// Informe completo de dependencias del motor local.
class DependencyReport {
  const DependencyReport({
    required this.statuses,
    required this.platformNote,
    required this.checkedAt,
  });

  final List<DependencyStatus> statuses;
  final String platformNote;
  final DateTime checkedAt;

  DependencyStatus? byId(String id) {
    for (final status in statuses) {
      if (status.id == id) return status;
    }
    return null;
  }

  DependencyStatus? get extractor => byId('yt-dlp');
  DependencyStatus? get ffmpeg => byId('ffmpeg');
  DependencyStatus? get deno => byId('deno');

  /// `true` si el motor local puede funcionar (yt-dlp + FFmpeg disponibles).
  bool get isLocalEngineReady =>
      (extractor?.isAvailable ?? false) && (ffmpeg?.isAvailable ?? false);
}

/// Resultado de intentar actualizar el extractor local.
class DependencyUpdateResult {
  const DependencyUpdateResult({required this.success, required this.message});

  final bool success;
  final String message;
}
