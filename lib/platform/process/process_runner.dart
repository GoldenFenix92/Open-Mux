/// Selecciona el ejecutor de procesos según la plataforma de compilación.
library;

import 'process_runner_stub.dart'
    if (dart.library.io) 'process_runner_io.dart'
    as implementation;

import 'process_runner_base.dart';

export 'process_runner_base.dart';

ProcessRunner createProcessRunner() => implementation.createProcessRunner();
