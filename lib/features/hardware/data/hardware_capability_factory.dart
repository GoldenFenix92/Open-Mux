/// Selecciona el adaptador de hardware en tiempo de compilación.
///
/// En Web se importa `WebHardwareCapabilityService` (package:web) y nunca se
/// enlaza `dart:io`; en escritorio/móvil se importa el adaptador IO.
library;

export './hardware_capability_factory_stub.dart'
    if (dart.library.io) 'hardware_capability_factory_io.dart'
    if (dart.library.js_interop) 'hardware_capability_factory_web.dart';
