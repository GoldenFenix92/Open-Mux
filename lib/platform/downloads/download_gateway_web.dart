import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'download_gateway_base.dart';

/// Descarga archivos en el navegador mediante Blob + `<a download>`.
class WebDownloadGateway implements DownloadGateway {
  const WebDownloadGateway();

  @override
  bool get supportsLocalFiles => false;

  @override
  Future<DownloadResult> saveBytes({
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    try {
      final data = Uint8List.fromList(bytes);
      final blob = web.Blob(
        <JSAny>[data.toJS].toJS,
        web.BlobPropertyBag(type: mimeType ?? 'application/octet-stream'),
      );
      final objectUrl = web.URL.createObjectURL(blob);
      final anchor = web.HTMLAnchorElement()
        ..href = objectUrl
        ..download = fileName
        ..style.display = 'none';
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      web.URL.revokeObjectURL(objectUrl);
      return DownloadResult(
        success: true,
        message: 'Descarga iniciada: $fileName',
        location: 'Descargas del navegador',
      );
    } catch (error) {
      return DownloadResult(
        success: false,
        message: 'El navegador no pudo iniciar la descarga: $error',
      );
    }
  }

  @override
  Future<String?> resolveOutputPath(String fileName) async => null;
}

DownloadGateway createDownloadGateway() => const WebDownloadGateway();
