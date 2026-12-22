import '../../domain/services/hardware_capability_service.dart';

/// Fallback para entornos no contemplados (no debería alcanzarse en Flutter).
HardwareCapabilityService createHardwareCapabilityService() {
  throw UnsupportedError(
    'No hay un adaptador de hardware disponible para esta plataforma.',
  );
}
