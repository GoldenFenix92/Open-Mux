import '../domain/services/hardware_capability_service.dart';
import '../../../../platform/process/process_runner.dart';
import './io_hardware_capability_service.dart';

HardwareCapabilityService createHardwareCapabilityService({
  ProcessRunner? processRunner,
}) => IoHardwareCapabilityService(processRunner: processRunner);
