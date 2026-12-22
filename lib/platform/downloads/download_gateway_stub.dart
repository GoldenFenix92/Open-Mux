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
  Future<String?> resolveOutputPath(String fileName) async => null;
}

DownloadGateway createDownloadGateway() => const UnsupportedDownloadGateway();
