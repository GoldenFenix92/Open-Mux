/// Orientación detectada en el video de origen.
enum DetectedOrientation { landscape, portrait, square }

extension DetectedOrientationX on DetectedOrientation {
  String get label => switch (this) {
    DetectedOrientation.landscape => 'Horizontal',
    DetectedOrientation.portrait => 'Vertical',
    DetectedOrientation.square => 'Cuadrada',
  };

  String get aspectLabel => switch (this) {
    DetectedOrientation.landscape => '16:9',
    DetectedOrientation.portrait => '9:16',
    DetectedOrientation.square => '1:1',
  };

  String get id => name;
}

/// Modelo de orientación de salida elegido por el usuario.
///
/// - [auto] y [original] conservan la orientación detectada sin forzar
///   transformaciones (el resultado mantiene el encuadre original).
/// - [landscape], [portrait] y [square] fuerzan un lienzo concreto aplicando
///   relleno (*pad*) cuando el video de origen no coincide con esa proporción.
enum OutputOrientation { auto, original, landscape, portrait, square }

extension OutputOrientationX on OutputOrientation {
  String get id => name;

  String get label => switch (this) {
    OutputOrientation.auto => 'Automática',
    OutputOrientation.original => 'Original',
    OutputOrientation.landscape => 'Horizontal 16:9',
    OutputOrientation.portrait => 'Vertical 9:16',
    OutputOrientation.square => 'Cuadrada 1:1',
  };

  String get description => switch (this) {
    OutputOrientation.auto =>
      'Detecta la orientación del contenido y conserva el encuadre original sin transformar.',
    OutputOrientation.original =>
      'Mantiene la orientación detectada en el video de origen.',
    OutputOrientation.landscape =>
      'Fuerza un lienzo horizontal 16:9 con relleno (pad) si el origen es vertical o cuadrado.',
    OutputOrientation.portrait =>
      'Fuerza un lienzo vertical 9:16 con relleno (pad) si el origen es horizontal o cuadrado.',
    OutputOrientation.square =>
      'Fuerza un lienzo cuadrado 1:1 con relleno (pad) si el origen no es cuadrado.',
  };

  /// `true` si la orientación fuerza un lienzo concreto en el renderizado.
  bool get isForced =>
      this == OutputOrientation.landscape ||
      this == OutputOrientation.portrait ||
      this == OutputOrientation.square;

  DetectedOrientation? get forcedDetected => switch (this) {
    OutputOrientation.landscape => DetectedOrientation.landscape,
    OutputOrientation.portrait => DetectedOrientation.portrait,
    OutputOrientation.square => DetectedOrientation.square,
    OutputOrientation.auto => null,
    OutputOrientation.original => null,
  };

  /// Explica qué transformación se aplicará en el renderizado.
  String effectFor(DetectedOrientation detected) {
    switch (this) {
      case OutputOrientation.auto:
      case OutputOrientation.original:
        return 'Sin recorte ni relleno: se conserva el encuadre ${detected.label.toLowerCase()} (${detected.aspectLabel}) detectado.';
      case OutputOrientation.landscape:
        return detected == DetectedOrientation.landscape
            ? 'El origen ya es horizontal; se mantiene la proporción 16:9 sin relleno.'
            : 'Se aplicará relleno (pad) con barras para ajustar al lienzo horizontal 16:9.';
      case OutputOrientation.portrait:
        return detected == DetectedOrientation.portrait
            ? 'El origen ya es vertical; se mantiene la proporción 9:16 sin relleno.'
            : 'Se aplicará relleno (pad) con barras para ajustar al lienzo vertical 9:16.';
      case OutputOrientation.square:
        return detected == DetectedOrientation.square
            ? 'El origen ya es cuadrado; se mantiene 1:1 sin relleno.'
            : 'Se aplicará relleno (pad) con barras para ajustar al lienzo cuadrado 1:1.';
    }
  }

  static OutputOrientation fromId(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    for (final item in OutputOrientation.values) {
      if (item.name == value || item.id == value) return item;
    }
    return OutputOrientation.original;
  }
}

/// Clasifica una resolución en orientación. Si faltan dimensiones devuelve
/// [DetectedOrientation.landscape] como valor seguro por defecto.
DetectedOrientation detectMediaOrientation(int? width, int? height) {
  if (width == null || height == null || width <= 0 || height <= 0) {
    return DetectedOrientation.landscape;
  }
  if (width > height) return DetectedOrientation.landscape;
  if (height > width) return DetectedOrientation.portrait;
  return DetectedOrientation.square;
}
