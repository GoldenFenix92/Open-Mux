/// Error controlado de un motor de extracción o procesamiento.
class EngineException implements Exception {
  const EngineException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Alias de compatibilidad con el nombre anterior del contrato.
typedef BackendException = EngineException;
