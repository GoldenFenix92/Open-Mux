import 'dart:async';

import 'process_runner_base.dart';

/// Implementación para entornos sin procesos locales (Web).
class StubProcessRunner implements ProcessRunner {
  const StubProcessRunner();

  @override
  bool get supportsProcesses => false;

  @override
  Future<ProcessRunResult> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
    String? workingDirectory,
    Map<String, String>? environment,
  }) async {
    return ProcessRunResult(
      exitCode: 127,
      stderr:
          'No se pueden ejecutar procesos nativos en este entorno ($executable).',
    );
  }

  @override
  ProcessSession start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) {
    return _StubProcessSession(
      'No se pueden ejecutar procesos nativos en este entorno ($executable).',
    );
  }

  @override
  Future<bool> exists(String executable) async => false;
}

class _StubProcessSession implements ProcessSession {
  _StubProcessSession(this.message)
    : _lines = Stream<ProcessLine>.value(
        ProcessLine(message, isError: true),
      );

  final String message;
  final Stream<ProcessLine> _lines;

  @override
  Stream<ProcessLine> get lines => _lines;

  @override
  Future<int> get exitCode async => 127;

  @override
  Future<void> kill() async {}
}

ProcessRunner createProcessRunner() => const StubProcessRunner();
