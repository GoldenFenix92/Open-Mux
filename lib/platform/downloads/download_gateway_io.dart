import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'download_gateway_base.dart';

/// Guarda descargas en la carpeta Descargas/OpenMux en escritorio y móvil.
class IoDownloadGateway implements DownloadGateway {
  const IoDownloadGateway();

  @override
  bool get supportsLocalFiles => true;

  @override
  Future<DownloadResult> saveBytes({
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    try {
      final path = await resolveOutputPath(fileName);
      if (path == null) {
        return const DownloadResult(
          success: false,
          message: 'No se pudo resolver la carpeta de descargas.',
        );
      }
      await File(path).writeAsBytes(bytes, flush: true);
      return DownloadResult(
        success: true,
        message: 'Archivo guardado en $path',
        location: path,
      );
    } catch (error) {
      return DownloadResult(
        success: false,
        message: 'No se pudo guardar el archivo: $error',
      );
    }
  }

  @override
  Future<DownloadResult> downloadFromUrl(
    DownloadFromUrlRequest request,
  ) async {
    try {
      final savePath = await _resolveSavePath(
        fileName: request.fileName,
        preferredLocation: request.saveLocation,
      );
      if (savePath == null) {
        return const DownloadResult(
          success: false,
          message: 'No se pudo resolver la carpeta de destino.',
        );
      }

      final directory = Directory(p.dirname(savePath));
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      final client = http.Client();
      try {
        final requestStream = await client.send(
          http.Request('get', request.url),
        );

        if (requestStream.statusCode < 200 ||
            requestStream.statusCode >= 300) {
          return DownloadResult(
            success: false,
            message:
                'El servidor respondió con error HTTP ${requestStream.statusCode}.',
          );
        }

        final contentLength = requestStream.contentLength;
        var received = 0;
        final sink = File(savePath).openWrite();

        await for (final chunk in requestStream.stream) {
          received += chunk.length;
          sink.add(chunk);
          request.onProgress?.call(
            DownloadProgress(receivedBytes: received, totalBytes: contentLength),
          );
        }

        await sink.close();

        return DownloadResult(
          success: true,
          message: 'Descarga completa: $savePath',
          location: savePath,
        );
      } finally {
        client.close();
      }
    } catch (error) {
      return DownloadResult(
        success: false,
        message: 'No se pudo descargar el archivo: $error',
      );
    }
  }

  @override
  Future<String?> resolveOutputPath(String fileName) async {
    final directory = await _resolveDirectory();
    if (directory == null) return null;
    final folder = Directory(p.join(directory.path, 'OpenMux'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return p.join(folder.path, _safeFileName(fileName));
  }

  /// Resuelve la ruta de destino permitiendo que el usuario elija la ubicación.
  Future<String?> _resolveSavePath({
    required String fileName,
    String? preferredLocation,
  }) async {
    final preferred = preferredLocation?.trim() ?? '';
    final Directory? folder;
    if (preferred.isNotEmpty) {
      // El usuario puede escribir una carpeta que aún no exista; se crea al
      // iniciar la descarga en lugar de ignorar su elección.
      folder = Directory(preferred);
    } else {
      folder = await _resolveDirectory();
    }

    if (folder == null) return null;
    return p.join(folder.path, _safeFileName(fileName));
  }

  Future<Directory?> _resolveDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {
      // Algunas plataformas (iOS) no exponen carpeta de descargas pública.
    }
    try {
      final documents = await getApplicationDocumentsDirectory();
      return Directory(p.join(documents.path, 'Descargas'));
    } catch (_) {
      return null;
    }
  }

  @override
  List<String> suggestedFolders() {
    final paths = <String>[];
    void addIfNotEmpty(String? value) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty && !paths.contains(trimmed)) {
        paths.add(trimmed);
      }
    }

    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'] ?? '';
      if (userProfile.isNotEmpty) {
        addIfNotEmpty(p.join(userProfile, 'Downloads'));
        addIfNotEmpty(p.join(userProfile, 'Descargas'));
        addIfNotEmpty(p.join(userProfile, 'Documents'));
        addIfNotEmpty(p.join(userProfile, 'Desktop'));
      }
      final systemDrive = Platform.environment['SystemDrive'] ?? 'C:';
      addIfNotEmpty(p.join(systemDrive, 'Users', 'Public', 'Downloads'));
    } else {
      final home = Platform.environment['HOME'] ?? '';
      if (home.isNotEmpty) {
        addIfNotEmpty(p.join(home, 'Downloads'));
        addIfNotEmpty(p.join(home, 'Documents'));
        addIfNotEmpty(p.join(home, 'Desktop'));
      }
    }
    return List.unmodifiable(paths);
  }

  @override
  Future<bool> openContainingFolder(String path) async {
    try {
      final fileOrDir = FileSystemEntity.typeSync(path);
      final isFile = fileOrDir == FileSystemEntityType.file;
      final target = isFile ? p.dirname(path) : path;
      final Directory dir = Directory(target);
      if (!await dir.exists()) return false;

      if (Platform.isWindows) {
        if (isFile) {
          // `/select,` abre el explorador con el archivo resaltado.
          await Process.run('explorer.exe', <String>['/select,', path]);
        } else {
          await Process.run('explorer.exe', <String>[target]);
        }
      } else if (Platform.isMacOS) {
        if (isFile) {
          await Process.run('open', <String>['-R', path]);
        } else {
          await Process.run('open', <String>[target]);
        }
      } else {
        await Process.run('xdg-open', <String>[target]);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _safeFileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .trim();
    return cleaned.isEmpty ? 'open_mux_salida' : cleaned;
  }
}

DownloadGateway createDownloadGateway() => const IoDownloadGateway();