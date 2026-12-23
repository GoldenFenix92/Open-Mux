import 'url_validator.dart';

/// Resultado de analizar un lote de URLs pegado por el usuario.
class BatchParseResult {
  const BatchParseResult({
    required this.accepted,
    required this.duplicates,
    required this.invalid,
  });

  final List<Uri> accepted;
  final List<String> duplicates;
  final List<String> invalid;

  bool get hasAccepted => accepted.isNotEmpty;

  String get summary {
    final parts = <String>[
      '${accepted.length} ${accepted.length == 1 ? 'enlace añadido' : 'enlaces añadidos'}',
      if (duplicates.isNotEmpty)
        '${duplicates.length} ${duplicates.length == 1 ? 'duplicado omitido' : 'duplicados omitidos'}',
      if (invalid.isNotEmpty)
        '${invalid.length} ${invalid.length == 1 ? 'entrada inválida' : 'entradas inválidas'}',
    ];
    return parts.join(' · ');
  }
}

/// Parsea lotes de URLs (una por línea o separadas por espacios/comas),
/// valida cada enlace y elimina duplicados dentro del lote y frente a los
/// enlaces ya existentes.
class BatchUrlParser {
  const BatchUrlParser({this.validator = const UrlValidator()});

  final UrlValidator validator;

  BatchParseResult parse(String raw, {Iterable<Uri> existing = const <Uri>[]}) {
    final seen = existing.map(normalizeKey).toSet();
    final accepted = <Uri>[];
    final duplicates = <String>[];
    final invalid = <String>[];

    final tokens = raw.split(RegExp(r'[\s,]+'));
    for (final token in tokens) {
      final cleaned = _cleanToken(token);
      if (cleaned.isEmpty) continue;
      final validation = validator.validate(cleaned);
      if (!validation.isValid) {
        invalid.add(cleaned);
        continue;
      }
      final uri = normalizeUri(validation.uri!);
      final key = normalizeKey(uri);
      if (!seen.add(key)) {
        duplicates.add(cleaned);
      } else {
        accepted.add(uri);
      }
    }

    return BatchParseResult(
      accepted: List<Uri>.unmodifiable(accepted),
      duplicates: List<String>.unmodifiable(duplicates),
      invalid: List<String>.unmodifiable(invalid),
    );
  }

  static String _cleanToken(String token) {
    var value = token.trim();
    value = value.replaceAll(RegExp(r'''^[<(\["']+|[>)\]"']+$'''), '');
    value = value.replaceAll(RegExp(r'[.,;]+$'), '');
    return value.trim();
  }

  /// Normaliza esquema/host y elimina el fragmento.
  static Uri normalizeUri(Uri uri) {
    final normalized = Uri(
      scheme: uri.scheme.toLowerCase(),
      userInfo: uri.userInfo,
      host: uri.host.toLowerCase(),
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
      query: uri.hasQuery ? uri.query : null,
    );
    return normalized;
  }

  /// Clave de deduplicación: host/esquema en minúsculas, sin fragmento y sin
  /// barra final redundante en la ruta.
  static String normalizeKey(Uri uri) {
    final normalized = normalizeUri(uri);
    var path = normalized.path;
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return normalized
        .replace(path: path.isEmpty ? '/' : path)
        .toString();
  }
}
