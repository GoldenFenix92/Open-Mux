import '../../../platform/process/process_runner.dart';
import '../domain/entities/dependency_status.dart';
import '../domain/services/dependency_service.dart';

/// Implementación de escritorio/móvil de [DependencyService].
///
/// Ejecuta `--version` sobre los binarios del sistema y permite actualizar
/// yt-dlp con `yt-dlp -U`. Todo se inyecta mediante [ProcessRunner].
class LocalDependencyService implements DependencyService {
  const LocalDependencyService(this._runner);

  final ProcessRunner _runner;

  @override
  Future<DependencyReport> check() async {
    final now = DateTime.now();
    if (!_runner.supportsProcesses) {
      return DependencyReport(
        statuses: const <DependencyStatus>[
          DependencyStatus(
            id: 'yt-dlp',
            displayName: 'yt-dlp (extractor)',
            executable: 'yt-dlp',
            availability: DependencyAvailability.unavailableOnPlatform,
          ),
          DependencyStatus(
            id: 'ffmpeg',
            displayName: 'FFmpeg',
            executable: 'ffmpeg',
            availability: DependencyAvailability.unavailableOnPlatform,
          ),
          DependencyStatus(
            id: 'deno',
            displayName: 'Deno (runtime JS opcional)',
            executable: 'deno',
            availability: DependencyAvailability.unavailableOnPlatform,
            required: false,
          ),
        ],
        platformNote:
            'Los binarios locales solo pueden ejecutarse en la app de escritorio. En Web y en el worker remoto las dependencias se instalan en el servidor.',
        checkedAt: now,
      );
    }

    final statuses = <DependencyStatus>[
      await _probe(
        id: 'yt-dlp',
        displayName: 'yt-dlp (extractor)',
        executable: 'yt-dlp',
        arguments: const <String>['--version'],
        required: true,
        canUpdate: true,
        parser: (output) => output.trim().split(RegExp(r'\r?\n')).first.trim(),
        missingHint:
            'Instala yt-dlp y añádelo al PATH (por ejemplo: winget install yt-dlp.yt-dlp, pipx install yt-dlp o descarga el binario oficial).',
      ),
      await _probe(
        id: 'ffmpeg',
        displayName: 'FFmpeg',
        executable: 'ffmpeg',
        arguments: const <String>['-version'],
        required: true,
        canUpdate: false,
        parser: (output) {
          final firstLine = output.trim().split(RegExp(r'\r?\n')).first.trim();
          final match = RegExp(r'ffmpeg version (\S+)').firstMatch(firstLine);
          return match?.group(1) ?? firstLine;
        },
        missingHint:
            'Instala FFmpeg (con libx264, libvpx-vp9, libsvtav1, libmp3lame, aac y libopus) y añádelo al PATH.',
      ),
      await _probe(
        id: 'deno',
        displayName: 'Deno (runtime JS opcional)',
        executable: 'deno',
        arguments: const <String>['--version'],
        required: false,
        canUpdate: false,
        parser: (output) => output.trim().split(RegExp(r'\r?\n')).first.trim(),
        missingHint:
            'Opcional: yt-dlp usa Deno como runtime JavaScript para algunos extractores. Instálalo desde deno.com si lo necesitas.',
      ),
    ];

    final missing = statuses
        .where((status) => status.required && !status.isAvailable)
        .map((status) => status.displayName)
        .toList(growable: false);

    return DependencyReport(
      statuses: List.unmodifiable(statuses),
      platformNote: missing.isEmpty
          ? 'El motor local está listo: yt-dlp y FFmpeg se encontraron en el PATH.'
          : 'Faltan dependencias obligatorias: ${missing.join(', ')}. Mientras falten, añade un worker o Cobalt en la configuración para usar el fallback.',
      checkedAt: now,
    );
  }

  Future<DependencyStatus> _probe({
    required String id,
    required String displayName,
    required String executable,
    required List<String> arguments,
    required bool required,
    required bool canUpdate,
    required String Function(String output) parser,
    required String missingHint,
  }) async {
    final result = await _runner.run(
      executable,
      arguments,
      timeout: const Duration(seconds: 12),
    );
    if (result.timedOut) {
      return DependencyStatus(
        id: id,
        displayName: displayName,
        executable: executable,
        availability: DependencyAvailability.missing,
        detail: 'El comando tardó demasiado en responder.',
        required: required,
        canUpdate: canUpdate,
      );
    }
    if (result.exitCode == 0 && result.stdout.trim().isNotEmpty) {
      return DependencyStatus(
        id: id,
        displayName: displayName,
        executable: executable,
        availability: DependencyAvailability.available,
        version: parser(result.stdout),
        detail: 'Detectado en el PATH.',
        required: required,
        canUpdate: canUpdate,
      );
    }
    final errorText = result.stderr.trim();
    return DependencyStatus(
      id: id,
      displayName: displayName,
      executable: executable,
      availability: DependencyAvailability.missing,
      detail: errorText.isEmpty ? missingHint : '$missingHint ($errorText)',
      required: required,
      canUpdate: canUpdate,
    );
  }

  @override
  Future<DependencyUpdateResult> updateExtractor() async {
    if (!_runner.supportsProcesses) {
      return const DependencyUpdateResult(
        success: false,
        message:
            'La actualización del extractor solo está disponible en la app de escritorio.',
      );
    }
    final result = await _runner.run(
      'yt-dlp',
      const <String>['-U'],
      timeout: const Duration(minutes: 2),
    );
    final output = <String>[
      ...result.stdout.trim().split(RegExp(r'\r?\n')),
      ...result.stderr.trim().split(RegExp(r'\r?\n')),
    ].where((line) => line.trim().isNotEmpty).toList();
    final detail = output.isEmpty ? '' : output.last.trim();
    if (result.isSuccess) {
      return DependencyUpdateResult(
        success: true,
        message: detail.isEmpty
            ? 'yt-dlp se actualizó correctamente.'
            : 'yt-dlp actualizado: $detail',
      );
    }
    if (result.timedOut) {
      return const DependencyUpdateResult(
        success: false,
        message: 'La actualización de yt-dlp agotó el tiempo de espera.',
      );
    }
    return DependencyUpdateResult(
      success: false,
      message: detail.isEmpty
          ? 'No se pudo actualizar yt-dlp (código ${result.exitCode}).'
          : 'No se pudo actualizar yt-dlp: $detail',
    );
  }
}

DependencyService createDependencyService(ProcessRunner runner) =>
    LocalDependencyService(runner);
