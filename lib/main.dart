import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'infrastructure/hardware/hardware_capability_factory.dart';
import 'infrastructure/media/media_processing_factory.dart';
import 'presentation/state/workspace_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  final controller = WorkspaceController(
    hardwareService: createHardwareCapabilityService(),
    backend: createMediaProcessingBackend(config),
    isWeb: kIsWeb,
  );

  // El análisis de hardware es asíncrono; la UI muestra su estado de carga.
  unawaited(controller.initialize());

  runApp(OpenMuxApp(controller: controller));
}
