import '../entities/dependency_status.dart';

/// Comprueba dependencias del motor local: yt-dlp, FFmpeg y Deno opcional.
abstract interface class DependencyService {
  Future<DependencyReport> check();

  /// Actualiza el extractor (yt-dlp) cuando está disponible en escritorio.
  Future<DependencyUpdateResult> updateExtractor();
}
