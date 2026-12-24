import 'package:flutter/material.dart';

import '../../workspace/presentation/state/workspace_controller.dart';
import './widgets/hardware_diagnostic_card.dart';
import './widgets/quality_matrix_view.dart';

/// Pantalla de diagnóstico de hardware y matriz completa de calidades.
class HardwarePage extends StatelessWidget {
  const HardwarePage({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = controller.hardwareProfile;
    final matrix = controller.qualityMatrix;

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;

        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Hardware y capacidades',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Diagnóstico resumido del entorno y matriz de calidades habilitadas, '
                              'advertidas o bloqueadas. En Web el perfil siempre es conservador.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: controller.isLoadingHardware
                            ? null
                            : controller.refreshHardware,
                        icon: controller.isLoadingHardware
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: Text(
                          controller.isLoadingHardware
                              ? 'Analizando…'
                              : 'Volver a analizar',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (profile != null) ...<Widget>[
                    HardwareDiagnosticCard(profile: profile),
                    const SizedBox(height: 20),
                  ] else if (controller.hardwareError != null)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'No se pudo completar el diagnóstico de hardware.',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            controller.hardwareError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onErrorContainer,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (matrix != null) QualityMatrixView(matrix: matrix),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
