import '../../domain/services/hardware_capability_service.dart';
import 'web_hardware_capability_service.dart';

HardwareCapabilityService createHardwareCapabilityService() =>
    const WebHardwareCapabilityService();
