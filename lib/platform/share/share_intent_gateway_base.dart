/// Contrato para recibir enlaces compartidos desde el menú del sistema.
abstract interface class ShareIntentGateway {
  /// `true` si la plataforma puede recibir contenido compartido.
  bool get isSupported;

  /// Prepara la escucha y emite los enlaces compartidos (incluido el inicial).
  Future<void> initialize();

  Stream<Uri> get links;

  Future<void> dispose();
}

class NoopShareIntentGateway implements ShareIntentGateway {
  const NoopShareIntentGateway();

  @override
  bool get isSupported => false;

  @override
  Future<void> initialize() async {}

  @override
  Stream<Uri> get links => const Stream<Uri>.empty();

  @override
  Future<void> dispose() async {}
}
