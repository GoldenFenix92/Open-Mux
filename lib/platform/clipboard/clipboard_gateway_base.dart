/// Acceso abstraído al portapapeles del sistema/navegador.
library;

/// Acceso abstraído al portapapeles del sistema/navegador.
abstract interface class ClipboardGateway {
  /// Lee texto del portapapeles o devuelve `null` si no hay permiso.
  Future<String?> readText();

  /// Escribe texto en el portapapeles (best-effort).
  Future<void> writeText(String text);
}

class UnsupportedClipboardGateway implements ClipboardGateway {
  const UnsupportedClipboardGateway();

  @override
  Future<String?> readText() async => null;

  @override
  Future<void> writeText(String text) async {}
}
