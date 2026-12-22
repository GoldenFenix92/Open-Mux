/// Error controlado de un backend de inspección o procesamiento.
class BackendException implements Exception {
  const BackendException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}
