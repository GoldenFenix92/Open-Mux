import 'package:http/http.dart' as http;

import '../../../platform/process/process_runner.dart';
import '../domain/services/dependency_installer.dart';

/// En Web (y plataformas sin procesos nativos) nunca se instalan binarios.
DependencyInstaller createPlatformDependencyInstaller({
  required ProcessRunner processRunner,
  http.Client? httpClient,
}) => const UnsupportedDependencyInstaller();
