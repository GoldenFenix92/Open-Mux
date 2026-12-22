import 'package:flutter/material.dart';

import 'presentation/screens/workspace_shell.dart';
import 'presentation/state/workspace_controller.dart';
import 'presentation/theme/app_theme.dart';

/// Aplicación Open Mux (Material 3, tema claro/oscuro según el sistema).
class OpenMuxApp extends StatelessWidget {
  const OpenMuxApp({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Mux',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: WorkspaceShell(controller: controller),
    );
  }
}
