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

/// Progreso de una descarga en curso.
class DownloadProgress {
  const DownloadProgress({
    required this.receivedBytes,
    required this.totalBytes,
  });

  final int receivedBytes;
  final int? totalBytes;

  double get percent =>
      totalBytes != null && totalBytes! > 0 ? receivedBytes / totalBytes! : 0;
}

/// Parámetros para descargar un archivo desde una URL.
class DownloadFromUrlRequest {
  const DownloadFromUrlRequest({
    required this.url,
    required this.fileName,
    this.saveLocation,
    this.mimeType,
    this.onProgress,
  });

  final Uri url;
  final String fileName;
  final String? saveLocation;
  final String? mimeType;
  final void Function(DownloadProgress)? onProgress;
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

  /// Descarga un archivo desde [url] directamente al disco, permitiendo
  /// elegir la ubicación de destino y el nombre del archivo.
  ///
  /// Cuando [supportsLocalFiles] es `false` (Web), se inicia la descarga
  /// del navegador y se ignora [saveLocation].
  Future<DownloadResult> downloadFromUrl(DownloadFromUrlRequest request);

  /// Devuelve la ruta absoluta donde FFmpeg debe escribir [fileName].
  ///
  /// Solo está disponible cuando [supportsLocalFiles] es `true`.
  Future<String?> resolveOutputPath(String fileName);

  /// Carpetas sugeridas para elegir el destino de una descarga local.
  ///
  /// En plataformas sin acceso al sistema de archivos devuelve una lista vacía.
  List<String> suggestedFolders();

  /// Abre la carpeta que contiene [path] en el explorador de archivos.
  ///
  /// Devuelve `true` si se pudo abrir.
  Future<bool> openContainingFolder(String path);
}
