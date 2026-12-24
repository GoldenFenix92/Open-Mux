import 'dart:async';

import 'package:flutter/material.dart';

import './app.dart';
import './core/di/service_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final dependencies = await setupServiceLocator();

  // El análisis de hardware y la carga de la cola son asíncronos; la UI
  // muestra su estado de carga mientras tanto.
  unawaited(dependencies.workspaceController.initialize());
  unawaited(dependencies.integrityService.verifyOnStartupIfNeeded());

  runApp(
    OpenMuxApp(
      controller: dependencies.workspaceController,
      settingsController: dependencies.settingsController,
      themeController: dependencies.themeController,
      integrityService: dependencies.integrityService,
    ),
  );
}
