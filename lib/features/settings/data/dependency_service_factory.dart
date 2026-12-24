import '../../../platform/process/process_runner.dart';

import 'dependency_service_stub.dart'
    if (dart.library.io) 'dependency_service_io.dart'
    as implementation;
import '../domain/services/dependency_service.dart';

export '../domain/services/dependency_service.dart';

DependencyService createDependencyService(ProcessRunner runner) =>
    implementation.createDependencyService(runner);
