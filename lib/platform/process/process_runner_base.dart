/// Contratos neutrales para ejecutar procesos locales (yt-dlp, FFmpeg, Deno).
///
/// En Web no existen procesos nativos: el stub devuelve error controlado y
/// `supportsProcesses` es `false`. En escritorio/móvil se usa `dart:io`.
library;

/// Resultado de ejecutar un proceso hasta su finalización.
class ProcessRunResult {
  const ProcessRunResult({
    required this.exitCode,
    this.stdout = '',
    this.stderr = '',
    this.timedOut = false,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
  final bool timedOut;

  bool get isSuccess => !timedOut && exitCode == 0;
}

/// Línea emitida por un proceso en ejecución.
class ProcessLine {
  const ProcessLine(this.line, {this.isError = false});

  final String line;
  final bool isError;
}

/// Sesión de un proceso iniciado en segundo plano con salida por líneas.
abstract interface class ProcessSession {
  Stream<ProcessLine> get lines;

  /// Código de salida del proceso (puede ser negativo si fue terminado).
  Future<int> get exitCode;

  /// Termina el proceso de forma forzada. Debe ser idempotente.
  Future<void> kill();
}

/// Ejecutor de procesos locales inyectable para pruebas y adaptadores.
abstract interface class ProcessRunner {
  /// `true` si esta plataforma puede iniciar procesos nativos.
  bool get supportsProcesses;

  /// Ejecuta el proceso y recolecta su salida (con timeout opcional).
  Future<ProcessRunResult> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
    String? workingDirectory,
    Map<String, String>? environment,
  });

  /// Inicia un proceso y expone stdout/stderr línea por línea.
  ProcessSession start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  });

  /// Comprueba si el ejecutable está disponible en el `PATH` o ruta indicada.
  Future<bool> exists(String executable);
}
