import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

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
  Future<String?> resolveOutputPath(String fileName) async {
    if (Platform.isAndroid || Platform.isIOS) {
      if (Platform.isAndroid) {
        try {
          final status = await Permission.storage.status;
          if (!status.isGranted) {
            await Permission.storage.request();
          }
        } catch (_) {
          // En Android moderno el directorio de la app no requiere permiso.
        }
      }
    }
    final directory = await _resolveDirectory();
    if (directory == null) return null;
    final folder = Directory(p.join(directory.path, 'OpenMux'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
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

  static String _safeFileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .trim();
    return cleaned.isEmpty ? 'open_mux_salida' : cleaned;
  }
}

DownloadGateway createDownloadGateway() => const IoDownloadGateway();
