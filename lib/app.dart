import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import './core/theme/app_theme.dart';
import './features/settings/presentation/state/settings_controller.dart';
import './features/workspace/presentation/state/workspace_controller.dart';
import './features/workspace/presentation/workspace_shell.dart';

/// Aplicación Open Mux (Material 3, tema claro/oscuro según el sistema).
///
/// Inyecta los controladores construidos con `get_it` en Riverpod mediante
/// `ProviderScope.overrides`, de forma que la UI y las pruebas usan las mismas
/// fuentes de estado.
class OpenMuxApp extends StatelessWidget {
  const OpenMuxApp({
    super.key,
    required this.controller,
    required this.settingsController,
  });

  final WorkspaceController controller;
  final SettingsController settingsController;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: <Override>[
        workspaceControllerProvider.overrideWith((ref) => controller),
        settingsControllerProvider.overrideWith((ref) => settingsController),
      ],
      child: MaterialApp(
        title: 'Open Mux',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const WorkspaceShell(),
      ),
    );
  }
}
