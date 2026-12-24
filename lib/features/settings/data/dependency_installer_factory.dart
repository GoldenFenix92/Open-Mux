import 'package:http/http.dart' as http;

import '../../../platform/process/process_runner.dart';
import 'dependency_installer_stub.dart'
    if (dart.library.io) 'dependency_installer_io.dart'
    as implementation;
import '../domain/services/dependency_installer.dart';

export '../domain/entities/dependency_install.dart';
export '../domain/services/dependency_installer.dart';

/// Crea el instalador de dependencias adecuado para la plataforma actual.
///
/// En Web devuelve [UnsupportedDependencyInstaller]; en escritorio/móvil usa
/// la implementación IO, aunque el controlador solo ofrece instalar en
/// escritorio.
DependencyInstaller createDependencyInstaller({
  required ProcessRunner processRunner,
  http.Client? httpClient,
}) => implementation.createPlatformDependencyInstaller(
  processRunner: processRunner,
  httpClient: httpClient,
);
