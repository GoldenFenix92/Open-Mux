import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'process_runner_base.dart';

/// Implementación de procesos locales usando `dart:io`.
class IoProcessRunner implements ProcessRunner {
  const IoProcessRunner();

  @override
  bool get supportsProcesses => true;

  @override
  Future<ProcessRunResult> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 20),
    String? workingDirectory,
    Map<String, String>? environment,
  }) async {
    Process process;
    try {
      process = await Process.start(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        environment: environment == null
            ? null
            : <String, String>{...Platform.environment, ...environment},
        runInShell: false,
      );
    } on ProcessException catch (error) {
      return ProcessRunResult(exitCode: 127, stderr: error.message);
    } catch (error) {
      return ProcessRunResult(exitCode: 127, stderr: error.toString());
    }

    final stdoutFuture = process.stdout.transform(utf8.decoder).join();
    final stderrFuture = process.stderr.transform(utf8.decoder).join();
    var timedOut = false;
    final timer = Timer(timeout, () {
      timedOut = true;
      process.kill();
    });

    try {
      final exitCode = await process.exitCode;
      final stdoutText = await stdoutFuture;
      final stderrText = await stderrFuture;
      return ProcessRunResult(
        exitCode: exitCode,
        stdout: stdoutText,
        stderr: stderrText,
        timedOut: timedOut,
      );
    } finally {
      timer.cancel();
    }
  }

  @override
  ProcessSession start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) {
    return _IoProcessSession(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
    );
  }

  @override
  Future<bool> exists(String executable) async {
    final trimmed = executable.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.contains('/') || trimmed.contains('\\')) {
      return File(trimmed).exists();
    }
    final finder = Platform.isWindows ? 'where' : 'which';
    try {
      final result = await run(finder, <String>[
        trimmed,
      ], timeout: const Duration(seconds: 5));
      return result.isSuccess && result.stdout.trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

class _IoProcessSession implements ProcessSession {
  _IoProcessSession(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) : _lines = StreamController<ProcessLine>.broadcast(),
       _exitCode = Completer<int>() {
    _start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
    );
  }

  final StreamController<ProcessLine> _lines;
  final Completer<int> _exitCode;
  Process? _process;
  bool _killed = false;

  @override
  Stream<ProcessLine> get lines => _lines.stream;

  @override
  Future<int> get exitCode => _exitCode.future;

  Future<void> _start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) async {
    try {
      final process = await Process.start(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        environment: environment == null
            ? null
            : <String, String>{...Platform.environment, ...environment},
        runInShell: false,
      );
      _process = process;
      if (_killed) {
        process.kill();
      }
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) => _lines.add(ProcessLine(line)),
            onError: (Object error) =>
                _lines.add(ProcessLine('$error', isError: true)),
          );
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) => _lines.add(ProcessLine(line, isError: true)),
            onError: (_) {},
          );
      final code = await process.exitCode;
      if (!_exitCode.isCompleted) _exitCode.complete(code);
    } on ProcessException catch (error) {
      _lines.add(ProcessLine(error.message, isError: true));
      if (!_exitCode.isCompleted) _exitCode.complete(127);
    } catch (error) {
      _lines.add(ProcessLine(error.toString(), isError: true));
      if (!_exitCode.isCompleted) _exitCode.complete(127);
    } finally {
      // Deja que los listeners procesen las últimas líneas antes de cerrar.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (!_lines.isClosed) {
        await _lines.close();
      }
    }
  }

  @override
  Future<void> kill() async {
    _killed = true;
    final process = _process;
    if (process != null) {
      process.kill();
    }
  }
}

ProcessRunner createProcessRunner() => const IoProcessRunner();
