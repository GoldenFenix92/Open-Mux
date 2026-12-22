import '../../domain/services/hardware_capability_service.dart';
import 'io_hardware_capability_service.dart';

HardwareCapabilityService createHardwareCapabilityService() =>
    const IoHardwareCapabilityService();
