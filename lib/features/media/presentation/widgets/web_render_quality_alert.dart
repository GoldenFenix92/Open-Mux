import 'package:flutter/material.dart';

import '../../../workspace/presentation/state/workspace_controller.dart';
import './render_quality_alert.dart';

/// Alerta explícita de calidad de renderizado para la versión Web.
///
/// Se usa cuando la aplicación corre en navegador (`kIsWeb`/controlador Web) y
/// la selección actual incluye opciones marcadas con `requiresWarning`.
class WebRenderQualityAlert extends StatelessWidget {
  const WebRenderQualityAlert({
    super.key,
    required this.warnings,
    required this.acknowledged,
    required this.onAcknowledgedChanged,
  });

  final List<QualityWarningItem> warnings;
  final bool acknowledged;
  final ValueChanged<bool> onAcknowledgedChanged;

  @override
  Widget build(BuildContext context) {
    return RenderQualityAlert(
      warnings: warnings,
      isWeb: true,
      acknowledged: acknowledged,
      onAcknowledgedChanged: onAcknowledgedChanged,
    );
  }
}
