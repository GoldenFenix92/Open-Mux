import '../domain/services/hardware_capability_service.dart';
import '../../../../platform/process/process_runner.dart';

/// Fallback para entornos no contemplados (no debería alcanzarse en Flutter).
HardwareCapabilityService createHardwareCapabilityService({
  ProcessRunner? processRunner,
}) {
  throw UnsupportedError(
    'No hay un adaptador de hardware disponible para esta plataforma.',
  );
}
