import 'download_gateway_base.dart';

/// Fallback para entornos sin descargas locales (no debería usarse en Web).
class UnsupportedDownloadGateway implements DownloadGateway {
  const UnsupportedDownloadGateway();

  @override
  bool get supportsLocalFiles => false;

  @override
  Future<DownloadResult> saveBytes({
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  }) async {
    return DownloadResult(
      success: false,
      message: 'Este entorno no permite guardar archivos ($fileName).',
    );
  }

  @override
  Future<DownloadResult> downloadFromUrl(
    DownloadFromUrlRequest request,
  ) async {
    return DownloadResult(
      success: false,
      message: 'Este entorno no permite descargar archivos.',
    );
  }

  @override
  Future<String?> resolveOutputPath(String fileName) async => null;

  @override
  List<String> suggestedFolders() => const <String>[];

  @override
  Future<bool> openContainingFolder(String path) async => false;
}

DownloadGateway createDownloadGateway() => const UnsupportedDownloadGateway();