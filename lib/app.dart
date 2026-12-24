import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import './core/security/integrity_verification_service.dart';
import './core/theme/app_theme.dart';
import './core/theme/theme_config_service.dart';
import './features/settings/presentation/state/settings_controller.dart';
import './features/workspace/presentation/state/workspace_controller.dart';
import './features/workspace/presentation/workspace_shell.dart';

/// Aplicación Open Mux (Material 3: Light, Dark, variantes y Personalizado).
///
/// Inyecta los controladores construidos con `get_it` en Riverpod mediante
/// `ProviderScope.overrides`, de forma que la UI y las pruebas usan las mismas
/// fuentes de estado.
class OpenMuxApp extends StatelessWidget {
  const OpenMuxApp({
    super.key,
    required this.controller,
    required this.settingsController,
    this.themeController,
    this.integrityService,
  });

  final WorkspaceController controller;
  final SettingsController settingsController;
  final ThemeController? themeController;
  final IntegrityVerificationService? integrityService;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: <Override>[
        workspaceControllerProvider.overrideWith((ref) => controller),
        settingsControllerProvider.overrideWith((ref) => settingsController),
        if (themeController != null)
          themeControllerProvider.overrideWith((ref) => themeController!),
        if (integrityService != null)
          integrityServiceProvider.overrideWith((ref) => integrityService!),
      ],
      child: const _ThemedMaterialApp(),
    );
  }
}

class _ThemedMaterialApp extends ConsumerWidget {
  const _ThemedMaterialApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeConfig = ref.watch(themeControllerProvider);
    final resolved = AppTheme.resolve(themeConfig);

    return MaterialApp(
      title: 'Open Mux',
      debugShowCheckedModeBanner: false,
      theme: resolved.light,
      darkTheme: resolved.dark,
      themeMode: resolved.mode,
      home: const WorkspaceShell(),
    );
  }
}
