/// Resultado de guardar una descarga en el almacenamiento del usuario.
class DownloadResult {
  const DownloadResult({
    required this.success,
    required this.message,
    this.location,
  });

  final bool success;
  final String message;
  final String? location;
}

/// Guarda archivos generados por el motor en la plataforma actual.
abstract interface class DownloadGateway {
  /// `true` si la plataforma expone una carpeta de descargas local.
  bool get supportsLocalFiles;

  /// Guarda [bytes] con el nombre [fileName] en la carpeta de descargas.
  Future<DownloadResult> saveBytes({
    required String fileName,
    required List<int> bytes,
    String? mimeType,
  });

  /// Devuelve la ruta absoluta donde FFmpeg debe escribir [fileName].
  ///
  /// Solo está disponible cuando [supportsLocalFiles] es `true`.
  Future<String?> resolveOutputPath(String fileName);
}
