import 'package:path/path.dart' as p;

/// Contrato por plataforma para aislar rutas, binarios locales y comandos de
/// escritorio sin asumir `C:\` ni `.exe` fuera de Windows.
abstract interface class DesktopPlatformAdapter {
  String get osId;
  bool get isSupported;
  bool get requiresExecutablePermission;

  /// Nombre del binario local (`yt-dlp.exe` en Windows, `yt-dlp` en Linux).
  String executableFileName(String dependencyId);

  /// Carpetas de descarga sugeridas a partir de las variables de entorno.
  List<String> suggestedDownloadFolders(Map<String, String> environment);

  /// Comando del sistema para abrir la carpeta contenedora de [path].
  ({String executable, List<String> arguments}) openFolderCommand(
    String path, {
    required bool isFile,
  });
}

/// Adaptador específico para Windows.
class WindowsEngineAdapter implements DesktopPlatformAdapter {
  const WindowsEngineAdapter();

  @override
  String get osId => 'windows';

  @override
  bool get isSupported => true;

  @override
  bool get requiresExecutablePermission => false;

  @override
  String executableFileName(String dependencyId) {
    final clean = _sanitizeId(dependencyId);
    return clean.toLowerCase().endsWith('.exe') ? clean : '$clean.exe';
  }

  @override
  List<String> suggestedDownloadFolders(Map<String, String> environment) {
    final paths = <String>[];
    void addIfValid(String? raw) {
      final value = raw?.trim() ?? '';
      if (value.isNotEmpty && !paths.contains(value)) paths.add(value);
    }

    final userProfile = environment['USERPROFILE'] ?? '';
    if (userProfile.isNotEmpty) {
      addIfValid(p.windows.join(userProfile, 'Downloads'));
      addIfValid(p.windows.join(userProfile, 'Descargas'));
      addIfValid(p.windows.join(userProfile, 'Documents'));
      addIfValid(p.windows.join(userProfile, 'Desktop'));
    }
    final systemDrive = environment['SystemDrive'] ?? 'C:';
    addIfValid(p.windows.join(systemDrive, 'Users', 'Public', 'Downloads'));
    return List.unmodifiable(paths);
  }

  @override
  ({String executable, List<String> arguments}) openFolderCommand(
    String path, {
    required bool isFile,
  }) {
    if (isFile) {
      return (
        executable: 'explorer.exe',
        arguments: <String>['/select,', path],
      );
    }
    return (executable: 'explorer.exe', arguments: <String>[path]);
  }
}

/// Adaptador específico para Linux (XDG, sin rutas Windows ni sufijos `.exe`).
class LinuxEngineAdapter implements DesktopPlatformAdapter {
  const LinuxEngineAdapter();

  @override
  String get osId => 'linux';

  @override
  bool get isSupported => true;

  @override
  bool get requiresExecutablePermission => true;

  @override
  String executableFileName(String dependencyId) {
    final clean = _sanitizeId(dependencyId);
    return clean.toLowerCase().endsWith('.exe')
        ? clean.substring(0, clean.length - 4)
        : clean;
  }

  @override
  List<String> suggestedDownloadFolders(Map<String, String> environment) {
    final paths = <String>[];
    void addIfValid(String? raw) {
      final value = raw?.trim() ?? '';
      if (value.isNotEmpty && !paths.contains(value)) paths.add(value);
    }

    final home = environment['HOME'] ?? '';
    final xdgDownload = environment['XDG_DOWNLOAD_DIR'] ?? '';
    if (xdgDownload.isNotEmpty) {
      addIfValid(xdgDownload.replaceAll(r'$HOME', home));
    }
    if (home.isNotEmpty) {
      addIfValid(p.posix.join(home, 'Downloads'));
      addIfValid(p.posix.join(home, 'Descargas'));
      addIfValid(p.posix.join(home, 'Documents'));
      addIfValid(p.posix.join(home, 'Desktop'));
    }
    return List.unmodifiable(paths);
  }

  @override
  ({String executable, List<String> arguments}) openFolderCommand(
    String path, {
    required bool isFile,
  }) {
    final target = isFile ? p.posix.dirname(path) : path;
    return (executable: 'xdg-open', arguments: <String>[target]);
  }
}

/// Adaptador para macOS.
class MacOsEngineAdapter extends LinuxEngineAdapter {
  const MacOsEngineAdapter();

  @override
  String get osId => 'macos';

  @override
  ({String executable, List<String> arguments}) openFolderCommand(
    String path, {
    required bool isFile,
  }) {
    if (isFile) {
      return (executable: 'open', arguments: <String>['-R', path]);
    }
    return (executable: 'open', arguments: <String>[path]);
  }
}

/// Adaptador para entornos sin escritorio nativo (Web / móvil).
class UnsupportedDesktopPlatformAdapter implements DesktopPlatformAdapter {
  const UnsupportedDesktopPlatformAdapter();

  @override
  String get osId => 'unsupported';

  @override
  bool get isSupported => false;

  @override
  bool get requiresExecutablePermission => false;

  @override
  String executableFileName(String dependencyId) => _sanitizeId(dependencyId);

  @override
  List<String> suggestedDownloadFolders(Map<String, String> environment) =>
      const <String>[];

  @override
  ({String executable, List<String> arguments}) openFolderCommand(
    String path, {
    required bool isFile,
  }) {
    throw UnsupportedError(
      'La apertura de carpetas locales no está disponible en esta plataforma.',
    );
  }
}

/// Resuelve el adaptador de escritorio a partir de [operatingSystem].
DesktopPlatformAdapter resolveDesktopPlatformAdapter(String operatingSystem) {
  final normalized = operatingSystem.trim().toLowerCase();
  if (normalized.contains('windows')) return const WindowsEngineAdapter();
  if (normalized.contains('linux')) return const LinuxEngineAdapter();
  if (normalized.contains('mac') || normalized == 'darwin') {
    return const MacOsEngineAdapter();
  }
  return const UnsupportedDesktopPlatformAdapter();
}

String _sanitizeId(String raw) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  return cleaned.isEmpty ? 'bin' : cleaned;
}
