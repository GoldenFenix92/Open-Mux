/// Resultado de validar una URL introducida por el usuario.
class UrlValidationResult {
  const UrlValidationResult._({this.uri, this.error});

  const UrlValidationResult.valid(Uri uri) : this._(uri: uri);

  const UrlValidationResult.invalid(String error) : this._(error: error);

  final Uri? uri;
  final String? error;

  bool get isValid => uri != null;
}

/// Validación sintáctica de URLs compatible con todas las plataformas.
///
/// La verificación de que una plataforma concreta sea soportada, así como las
/// políticas anti-SSRF, corresponden al backend/worker de procesamiento.
class UrlValidator {
  const UrlValidator();

  UrlValidationResult validate(String rawInput) {
    final input = rawInput.trim();
    if (input.isEmpty) {
      return const UrlValidationResult.invalid(
        'Ingresa un enlace para inspeccionar.',
      );
    }

    final uri = Uri.tryParse(input);
    if (uri == null || !uri.hasScheme) {
      return const UrlValidationResult.invalid(
        'El enlace no tiene un formato válido. Debe comenzar con http:// o https://.',
      );
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return const UrlValidationResult.invalid(
        'Solo se admiten enlaces http:// o https://.',
      );
    }

    if (uri.host.isEmpty || !_looksLikeHost(uri.host)) {
      return const UrlValidationResult.invalid(
        'El enlace debe incluir un dominio o dirección IP válidos.',
      );
    }

    if (uri.userInfo.isNotEmpty) {
      return const UrlValidationResult.invalid(
        'Por seguridad, no se admiten credenciales incrustadas en el enlace.',
      );
    }

    return UrlValidationResult.valid(uri);
  }

  static bool _looksLikeHost(String host) {
    if (host == 'localhost') return true;
    if (host.contains('.')) return true;
    // IPv6 literal (por ejemplo [::1] → host contiene ':').
    if (host.contains(':')) return true;
    return false;
  }
}
