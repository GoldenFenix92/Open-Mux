import '../entities/dependency_install.dart';

/// Contrato para descargar, verificar e instalar binarios del motor local
/// (`yt-dlp`, `FFmpeg`) en la carpeta de datos de la aplicación.
///
/// Solo escritorio lo implementa; en Web se usa [UnsupportedDependencyInstaller]
/// para dejar claro que nunca se instalan binarios nativos en el navegador.
abstract interface class DependencyInstaller {
  /// `true` si la plataforma actual puede descargar y ejecutar binarios.
  bool get isSupported;

  /// `true` si la dependencia ya está instalada en la carpeta de datos.
  Future<bool> isInstalled(String dependencyId);

  /// Devuelve la ruta del binario instalado en la app, o el nombre de la
  /// dependencia para resolverla desde el `PATH` del sistema.
  Future<String> resolveExecutable(String dependencyId);

  /// Descarga, verifica integridad/versión e instala [dependencyIds].
  Future<DependencyInstallResult> install({
    required List<String> dependencyIds,
    void Function(DependencyInstallProgress progress)? onProgress,
  });
}

/// Implementación para plataformas donde no se permiten binarios nativos.
class UnsupportedDependencyInstaller implements DependencyInstaller {
  const UnsupportedDependencyInstaller();

  static const String unsupportedMessage =
      'La instalación de binarios nativos solo está disponible en la app de escritorio. '
      'En Web o móvil usa un worker remoto o Cobalt, o cambia a un perfil ligero.';

  @override
  bool get isSupported => false;

  @override
  Future<bool> isInstalled(String dependencyId) async => false;

  @override
  Future<String> resolveExecutable(String dependencyId) async => dependencyId;

  @override
  Future<DependencyInstallResult> install({
    required List<String> dependencyIds,
    void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    return const DependencyInstallResult(
      success: false,
      message: unsupportedMessage,
    );
  }
}
