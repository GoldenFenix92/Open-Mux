import '../../../platform/process/process_runner.dart';
import '../domain/entities/dependency_status.dart';
import '../domain/services/dependency_service.dart';

/// En Web no se pueden ejecutar binarios locales: se informa con claridad.
class UnavailableDependencyService implements DependencyService {
  const UnavailableDependencyService();

  @override
  Future<DependencyReport> check() async {
    return DependencyReport(
      statuses: const <DependencyStatus>[
        DependencyStatus(
          id: 'yt-dlp',
          displayName: 'yt-dlp (extractor)',
          executable: 'yt-dlp',
          availability: DependencyAvailability.unavailableOnPlatform,
          detail: 'Solo disponible en la app de escritorio.',
        ),
        DependencyStatus(
          id: 'ffmpeg',
          displayName: 'FFmpeg',
          executable: 'ffmpeg',
          availability: DependencyAvailability.unavailableOnPlatform,
          detail: 'Solo disponible en la app de escritorio.',
        ),
        DependencyStatus(
          id: 'deno',
          displayName: 'Deno (runtime JS opcional)',
          executable: 'deno',
          availability: DependencyAvailability.unavailableOnPlatform,
          detail: 'Solo disponible en la app de escritorio.',
          required: false,
        ),
      ],
      platformNote:
          'En Web el navegador no puede ejecutar yt-dlp, FFmpeg ni Deno. Configura un worker HTTP o una instancia de Cobalt autohospedada; allí se instalan las dependencias del servidor.',
      checkedAt: DateTime.now(),
    );
  }

  @override
  Future<DependencyUpdateResult> updateExtractor() async {
    return const DependencyUpdateResult(
      success: false,
      message:
          'En Web el extractor se actualiza en el servidor del worker, no desde el navegador.',
    );
  }
}

DependencyService createDependencyService(ProcessRunner runner) =>
    const UnavailableDependencyService();
