import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../platform/process/process_runner.dart';
import '../domain/entities/dependency_install.dart';
import '../domain/services/dependency_installer.dart';

/// Instalador de dependencias del motor local para escritorio.
///
/// Descarga `yt-dlp` y `FFmpeg` en la carpeta de datos de la aplicación
/// (`<soporte>/bin`), comprueba la integridad SHA-256/MD5 cuando la fuente
/// publica sumas oficiales y valida la versión ejecutando `--version` /
/// `-version` antes de dar la instalación por válida.
class IoDependencyInstaller implements DependencyInstaller {
  IoDependencyInstaller({
    required ProcessRunner processRunner,
    http.Client? httpClient,
    Future<Directory> Function()? supportDirectoryProvider,
    String? operatingSystem,
    String? architecture,
  }) : _processRunner = processRunner,
       _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null,
       _supportDirectoryProvider =
           supportDirectoryProvider ?? getApplicationSupportDirectory,
       _operatingSystem = (operatingSystem ?? Platform.operatingSystem)
           .toLowerCase(),
       _architecture = (architecture ?? _detectArchitecture()).toLowerCase();

  static const String ytDlpId = 'yt-dlp';
  static const String ffmpegId = 'ffmpeg';
  static const Set<String> knownIds = <String>{ytDlpId, ffmpegId};

  static const String _ytDlpBase =
      'https://github.com/yt-dlp/yt-dlp/releases/latest/download';

  final ProcessRunner _processRunner;
  final http.Client _httpClient;
  final bool _ownsClient;
  final Future<Directory> Function() _supportDirectoryProvider;
  final String _operatingSystem;
  final String _architecture;

  bool get _isWindows => _operatingSystem.contains('windows');
  bool get _isMac =>
      _operatingSystem.contains('mac') || _operatingSystem == 'darwin';
  bool get _isLinux => _operatingSystem.contains('linux');
  bool get _isArm =>
      _architecture.contains('arm') || _architecture.contains('aarch');

  @override
  bool get isSupported =>
      _processRunner.supportsProcesses && (_isWindows || _isMac || _isLinux);

  @override
  Future<bool> isInstalled(String dependencyId) async {
    try {
      final file = await _installedFile(dependencyId);
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> resolveExecutable(String dependencyId) async {
    try {
      final file = await _installedFile(dependencyId);
      if (await file.exists() && await file.length() > 0) return file.path;
    } catch (_) {
      // Si falla la carpeta de datos, se intenta el binario del PATH.
    }
    return dependencyId;
  }

  Future<Directory> _binDirectory() async {
    final support = await _supportDirectoryProvider();
    final dir = Directory(p.join(support.path, 'bin'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> _installedFile(String dependencyId) async {
    final bin = await _binDirectory();
    return File(p.join(bin.path, _executableName(dependencyId)));
  }

  String _executableName(String dependencyId) {
    final base = knownIds.contains(dependencyId)
        ? dependencyId
        : dependencyId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return _isWindows ? '$base.exe' : base;
  }

  @override
  Future<DependencyInstallResult> install({
    required List<String> dependencyIds,
    void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    if (!isSupported) {
      return const DependencyInstallResult(
        success: false,
        message: UnsupportedDependencyInstaller.unsupportedMessage,
      );
    }
    final requested = dependencyIds
        .map((id) => id.trim().toLowerCase())
        .where(knownIds.contains)
        .toSet()
        .toList(growable: false);
    final ids = requested.isEmpty
        ? knownIds.toList(growable: false)
        : requested;
    final installed = <String, String>{};
    Directory? workDir;
    try {
      final bin = await _binDirectory();
      workDir = await Directory.systemTemp.createTemp('openmux_deps_');
      for (var index = 0; index < ids.length; index++) {
        final id = ids[index];
        final target = File(p.join(bin.path, _executableName(id)));
        if (await target.exists() && await target.length() > 0) {
          final existingVersion = await _validateVersion(id, target.path);
          if (existingVersion != null) {
            installed[id] = target.path;
            _report(
              onProgress,
              id,
              index,
              ids.length,
              1,
              DependencyInstallPhase.completed,
              '$id ya estaba instalado y verificado ($existingVersion).',
            );
            continue;
          }
          try {
            await target.delete();
          } catch (_) {
            // Se intentará sobrescribir al copiar el binario nuevo.
          }
        }
        if (id == ytDlpId) {
          await _installYtDlp(
            target: target,
            workDir: workDir,
            index: index,
            total: ids.length,
            onProgress: onProgress,
          );
        } else if (id == ffmpegId) {
          await _installFfmpeg(
            target: target,
            workDir: workDir,
            index: index,
            total: ids.length,
            onProgress: onProgress,
          );
        }
        installed[id] = target.path;
      }
      return DependencyInstallResult(
        success: true,
        message:
            'Dependencias instaladas y verificadas en la carpeta de datos de Open Mux: ${ids.join(', ')}.',
        installedPaths: Map<String, String>.unmodifiable(installed),
      );
    } catch (error) {
      _report(
        onProgress,
        ids.isEmpty ? ytDlpId : ids.last,
        ids.isEmpty ? 0 : ids.length - 1,
        ids.isEmpty ? 1 : ids.length,
        0,
        DependencyInstallPhase.failed,
        'Error al instalar dependencias: $error',
      );
      return DependencyInstallResult(
        success: false,
        message: 'No se pudieron instalar las dependencias: $error',
      );
    } finally {
      if (workDir != null) {
        try {
          if (await workDir.exists()) await workDir.delete(recursive: true);
        } catch (_) {
          // Los temporales retenidos por el sistema se limpian después.
        }
      }
    }
  }

  Future<void> _installYtDlp({
    required File target,
    required Directory workDir,
    required int index,
    required int total,
    required void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    final asset = await _ytDlpAssetName();
    final downloadUri = Uri.parse('$_ytDlpBase/$asset');
    final file = File(p.join(workDir.path, asset));
    await _download(
      uri: downloadUri,
      destination: file,
      id: ytDlpId,
      index: index,
      total: total,
      from: 0.0,
      to: 0.72,
      onProgress: onProgress,
    );

    // Integridad: suma SHA-256 publicada junto al release oficial.
    _report(
      onProgress,
      ytDlpId,
      index,
      total,
      0.76,
      DependencyInstallPhase.verifying,
      'Verificando integridad SHA-256 de yt-dlp…',
    );
    final sumsUri = Uri.parse('$_ytDlpBase/SHA2-256SUMS');
    final sums = await _fetchText(sumsUri);
    final expected = _checksumFromSums(sums, asset);
    if (expected == null) {
      throw StateError('No se encontró la suma SHA-256 oficial para $asset.');
    }
    final actual = await _hashFile(file, useMd5: false);
    if (actual.toLowerCase() != expected.toLowerCase()) {
      throw StateError(
        'La verificación SHA-256 de yt-dlp falló. El archivo descargado no es válido.',
      );
    }
    await _installBinary(
      download: file,
      target: target,
      id: ytDlpId,
      index: index,
      total: total,
      onProgress: onProgress,
    );
  }

  Future<void> _installFfmpeg({
    required File target,
    required Directory workDir,
    required int index,
    required int total,
    required void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    final source = await _ffmpegSource();
    final archive = File(p.join(workDir.path, source.fileName));
    await _download(
      uri: Uri.parse(source.url),
      destination: archive,
      id: ffmpegId,
      index: index,
      total: total,
      from: 0.0,
      to: 0.55,
      onProgress: onProgress,
    );

    if (source.checksumUrl != null) {
      _report(
        onProgress,
        ffmpegId,
        index,
        total,
        0.6,
        DependencyInstallPhase.verifying,
        'Verificando integridad de FFmpeg…',
      );
      final checksumText = await _fetchText(Uri.parse(source.checksumUrl!));
      final expected = _extractChecksum(checksumText, source.checksumUseMd5);
      if (expected == null) {
        throw StateError('La suma de verificación de FFmpeg no es válida.');
      }
      final actual = await _hashFile(archive, useMd5: source.checksumUseMd5);
      if (actual.toLowerCase() != expected.toLowerCase()) {
        throw StateError(
          'La verificación de integridad de FFmpeg falló. El archivo descargado no es válido.',
        );
      }
    } else {
      _report(
        onProgress,
        ffmpegId,
        index,
        total,
        0.6,
        DependencyInstallPhase.verifying,
        'Esta plataforma no publica suma oficial de FFmpeg; se verificará la versión al ejecutarlo.',
      );
    }

    final extractDir = Directory(p.join(workDir.path, 'ffmpeg_extract'));
    if (!await extractDir.exists()) await extractDir.create(recursive: true);
    _report(
      onProgress,
      ffmpegId,
      index,
      total,
      0.68,
      DependencyInstallPhase.extracting,
      'Extrayendo FFmpeg…',
    );
    await _extractArchive(
      archive: archive,
      destination: extractDir,
      isZip: source.isZip,
    );
    final binaryName = _isWindows ? 'ffmpeg.exe' : 'ffmpeg';
    final extracted = await _findFile(extractDir, binaryName);
    if (extracted == null) {
      throw StateError(
        'El archivo descargado de FFmpeg no contiene el binario $binaryName.',
      );
    }
    final probeName = _isWindows ? 'ffprobe.exe' : 'ffprobe';
    final probe = await _findFile(extractDir, probeName);
    if (probe != null) {
      try {
        final bin = await _binDirectory();
        await probe.copy(p.join(bin.path, probeName));
      } catch (_) {
        // ffprobe es opcional.
      }
    }
    await _installBinary(
      download: extracted,
      target: target,
      id: ffmpegId,
      index: index,
      total: total,
      onProgress: onProgress,
      moveInsteadOfCopy: false,
    );
  }

  Future<void> _installBinary({
    required File download,
    required File target,
    required String id,
    required int index,
    required int total,
    required void Function(DependencyInstallProgress progress)? onProgress,
    bool moveInsteadOfCopy = true,
  }) async {
    _report(
      onProgress,
      id,
      index,
      total,
      0.88,
      DependencyInstallPhase.validating,
      'Instalando $id en la carpeta de datos de Open Mux…',
    );
    if (await target.exists()) {
      await target.delete();
    }
    if (moveInsteadOfCopy) {
      await download.copy(target.path);
    } else {
      await download.copy(target.path);
    }
    if (!_isWindows) {
      final chmod = await _processRunner.run('chmod', <String>[
        '+x',
        target.path,
      ], timeout: const Duration(seconds: 10));
      if (!chmod.isSuccess) {
        // Algunos sistemas no tienen chmod; la validación de versión decide.
      }
    }
    final version = await _validateVersion(id, target.path);
    if (version == null) {
      try {
        await target.delete();
      } catch (_) {}
      throw StateError(
        '$id se descargó pero no pudo ejecutarse correctamente. Se descartó el binario.',
      );
    }
    _report(
      onProgress,
      id,
      index,
      total,
      1,
      DependencyInstallPhase.completed,
      '$id instalado y verificado ($version).',
    );
  }

  Future<void> _download({
    required Uri uri,
    required File destination,
    required String id,
    required int index,
    required int total,
    required double from,
    required double to,
    required void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    _report(
      onProgress,
      id,
      index,
      total,
      from,
      DependencyInstallPhase.preparing,
      'Preparando descarga de $id…',
    );
    final request = http.Request('GET', uri);
    request.headers['User-Agent'] = 'OpenMux/1.0 (open-source; desktop)';
    final response = await _httpClient
        .send(request)
        .timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'HTTP ${response.statusCode} al descargar $id desde $uri.',
      );
    }
    final totalBytes = response.contentLength;
    final sink = destination.openWrite();
    var received = 0;
    var lastPercent = -1;
    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 60),
      )) {
        sink.add(chunk);
        received += chunk.length;
        final fraction = totalBytes != null && totalBytes > 0
            ? (received / totalBytes).clamp(0.0, 1.0)
            : 0.0;
        final percent = (fraction * 100).floor();
        if (percent != lastPercent) {
          lastPercent = percent;
          final local = from + (to - from) * fraction;
          final detail = totalBytes != null && totalBytes > 0
              ? '${_formatBytes(received)} / ${_formatBytes(totalBytes)}'
              : _formatBytes(received);
          _report(
            onProgress,
            id,
            index,
            total,
            local,
            DependencyInstallPhase.downloading,
            'Descargando $id… $detail',
            receivedBytes: received,
            totalBytes: totalBytes,
          );
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  Future<String> _fetchText(Uri uri) async {
    final response = await _httpClient
        .get(
          uri,
          headers: const <String, String>{
            'User-Agent': 'OpenMux/1.0 (open-source; desktop)',
          },
        )
        .timeout(const Duration(seconds: 45));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('HTTP ${response.statusCode} al consultar $uri.');
    }
    return response.body;
  }

  Future<String> _hashFile(File file, {required bool useMd5}) async {
    final digest = useMd5
        ? await md5.bind(file.openRead()).first
        : await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<String?> _validateVersion(String id, String executable) async {
    try {
      final args = id == ffmpegId
          ? const <String>['-version']
          : const <String>['--version'];
      final result = await _processRunner.run(
        executable,
        args,
        timeout: const Duration(seconds: 20),
      );
      if (!result.isSuccess) return null;
      final lines = result.stdout
          .trim()
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .toList();
      if (lines.isEmpty) return null;
      final first = lines.first.trim();
      if (id == ffmpegId) {
        final match = RegExp(r'ffmpeg version (\S+)').firstMatch(first);
        return match?.group(1) ?? first;
      }
      return first;
    } catch (_) {
      return null;
    }
  }

  Future<String> _ytDlpAssetName() async {
    if (_isWindows) return 'yt-dlp.exe';
    if (_isMac) return 'yt-dlp_macos';
    if (_isLinux) return _isArm ? 'yt-dlp_linux_aarch64' : 'yt-dlp_linux';
    throw StateError('Plataforma no soportada para yt-dlp: $_operatingSystem.');
  }

  Future<_FfmpegSource> _ffmpegSource() async {
    if (_isWindows) {
      return const _FfmpegSource(
        url: 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip',
        fileName: 'ffmpeg-release-essentials.zip',
        isZip: true,
        checksumUrl:
            'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip.sha256',
      );
    }
    if (_isMac) {
      return const _FfmpegSource(
        url: 'https://evermeet.cx/ffmpeg/getrelease/zip',
        fileName: 'ffmpeg_macos.zip',
        isZip: true,
      );
    }
    if (_isLinux) {
      final asset = _isArm
          ? 'ffmpeg-release-arm64-static.tar.xz'
          : 'ffmpeg-release-amd64-static.tar.xz';
      final url = 'https://johnvansickle.com/ffmpeg/releases/$asset';
      return _FfmpegSource(
        url: url,
        fileName: asset,
        isZip: false,
        checksumUrl: '$url.md5',
        checksumUseMd5: true,
      );
    }
    throw StateError('Plataforma no soportada para FFmpeg: $_operatingSystem.');
  }

  Future<void> _extractArchive({
    required File archive,
    required Directory destination,
    required bool isZip,
  }) async {
    final attempts = <List<String>>[];
    if (_isWindows) {
      attempts.add(<String>['-xf', archive.path, '-C', destination.path]);
      attempts.add(<String>[
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        "Expand-Archive -LiteralPath '${archive.path.replaceAll("'", "''")}' "
            "-DestinationPath '${destination.path.replaceAll("'", "''")}' -Force",
      ]);
    } else if (isZip) {
      attempts.add(<String>['-o', archive.path, '-d', destination.path]);
      attempts.add(<String>['-xf', archive.path, '-C', destination.path]);
    } else {
      attempts.add(<String>['-xJf', archive.path, '-C', destination.path]);
      attempts.add(<String>['-xf', archive.path, '-C', destination.path]);
    }
    final executables = _isWindows && attempts.length == 2
        ? const <String>['tar', 'powershell']
        : isZip && !_isWindows
        ? const <String>['unzip', 'tar']
        : const <String>['tar'];
    final errors = <String>[];
    for (var i = 0; i < attempts.length; i++) {
      final exe = i < executables.length
          ? executables[i]
          : (isZip ? 'tar' : 'unzip');
      final result = await _processRunner.run(
        exe,
        attempts[i],
        timeout: const Duration(minutes: 3),
      );
      if (result.isSuccess) return;
      errors.add(
        '${result.stderr.trim().isEmpty ? result.exitCode : result.stderr.trim()}',
      );
    }
    throw StateError(
      'No se pudo extraer el archivo de FFmpeg (${errors.join(' | ')}).',
    );
  }

  Future<File?> _findFile(Directory directory, String fileName) async {
    final targetName = fileName.toLowerCase();
    try {
      await for (final entity in directory.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File &&
            p.basename(entity.path).toLowerCase() == targetName) {
          return entity;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static String? _checksumFromSums(String text, String fileName) {
    for (final rawLine in text.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final candidateName = parts.last.replaceFirst(RegExp(r'^\*'), '');
      if (candidateName == fileName) return parts.first;
    }
    // Si solo hay un archivo en el listado, se usa su suma.
    final entries = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (entries.length == 1) {
      final parts = entries.first.split(RegExp(r'\s+'));
      if (parts.isNotEmpty) return parts.first;
    }
    return null;
  }

  static String? _extractChecksum(String text, bool useMd5) {
    final pattern = useMd5
        ? RegExp(r'\b[0-9a-fA-F]{32}\b')
        : RegExp(r'\b[0-9a-fA-F]{64}\b');
    return pattern.firstMatch(text)?.group(0);
  }

  void _report(
    void Function(DependencyInstallProgress progress)? onProgress,
    String id,
    int index,
    int total,
    double localFraction,
    DependencyInstallPhase phase,
    String message, {
    int receivedBytes = 0,
    int? totalBytes,
  }) {
    final global = total <= 0
        ? 0.0
        : ((index + localFraction.clamp(0.0, 1.0)) / total).clamp(0.0, 1.0);
    onProgress?.call(
      DependencyInstallProgress(
        dependencyId: id,
        phase: phase,
        fraction: global,
        message: message,
        receivedBytes: receivedBytes,
        totalBytes: totalBytes,
      ),
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String _detectArchitecture() {
    final env = Platform.environment;
    final raw =
        (env['PROCESSOR_ARCHITECTURE'] ??
                env['HOSTTYPE'] ??
                env['uname_m'] ??
                '')
            .toLowerCase();
    if (raw.contains('arm64') || raw.contains('aarch64') || raw == 'arm') {
      return 'arm64';
    }
    return 'x64';
  }

  Future<void> dispose() async {
    if (_ownsClient) _httpClient.close();
  }
}

class _FfmpegSource {
  const _FfmpegSource({
    required this.url,
    required this.fileName,
    required this.isZip,
    this.checksumUrl,
    this.checksumUseMd5 = false,
  });

  final String url;
  final String fileName;
  final bool isZip;
  final String? checksumUrl;
  final bool checksumUseMd5;
}

DependencyInstaller createPlatformDependencyInstaller({
  required ProcessRunner processRunner,
  http.Client? httpClient,
}) {
  return IoDependencyInstaller(
    processRunner: processRunner,
    httpClient: httpClient,
  );
}
