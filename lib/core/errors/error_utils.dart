import 'dart:async';

import '../../features/media/domain/errors/engine_exception.dart';

/// Convierte cualquier error en un mensaje legible para el usuario.
String describeError(Object error) {
  if (error is BackendException) return error.message;
  if (error is TimeoutException) {
    return 'La operación tardó demasiado. Verifica tu conexión o el estado del worker e inténtalo de nuevo.';
  }
  final raw = error.toString().trim();
  final cleaned = raw
      .replaceFirst(
        RegExp(r'^(Exception|Error|StateError|FormatException):\s*'),
        '',
      )
      .trim();
  return cleaned.isEmpty
      ? 'Ocurrió un error inesperado. Inténtalo de nuevo.'
      : cleaned;
}
