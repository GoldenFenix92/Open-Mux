/// Fases del proceso de descarga e instalación bajo demanda de dependencias.
enum DependencyInstallPhase {
  preparing,
  downloading,
  verifying,
  extracting,
  validating,
  completed,
  failed,
}

/// Progreso observable de la instalación de una dependencia concreta.
class DependencyInstallProgress {
  const DependencyInstallProgress({
    required this.dependencyId,
    required this.phase,
    required this.fraction,
    required this.message,
    this.receivedBytes = 0,
    this.totalBytes,
  });

  final String dependencyId;
  final DependencyInstallPhase phase;

  /// Avance global normalizado entre 0 y 1 (incluye todas las dependencias).
  final double fraction;
  final String message;
  final int receivedBytes;
  final int? totalBytes;

  double get localFraction {
    final total = totalBytes;
    if (total == null || total <= 0) return 0;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }
}

/// Resultado final de instalar un conjunto de dependencias.
class DependencyInstallResult {
  const DependencyInstallResult({
    required this.success,
    required this.message,
    this.installedPaths = const <String, String>{},
  });

  final bool success;
  final String message;

  /// Rutas absolutas de los binarios instalados y verificados.
  final Map<String, String> installedPaths;
}
