import 'package:flutter/material.dart';

import '../state/workspace_controller.dart';
import '../widgets/export_options_card.dart';
import '../widgets/hardware_summary_card.dart';
import '../widgets/metadata_preview_card.dart';
import '../widgets/responsible_use_notice.dart';
import '../widgets/tasks_panel.dart';
import '../widgets/url_input_card.dart';

/// Pantalla principal de trabajo: enlace, metadatos, exportación y tareas.
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.controller,
    required this.onOpenHardware,
  });

  final WorkspaceController controller;
  final VoidCallback onOpenHardware;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;
        final twoColumns = constraints.maxWidth >= 1180;

        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Descarga, convierte y renderiza',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Inspecciona un enlace, elige el formato de salida y supervisa el progreso de cada tarea. '
              'Las opciones disponibles se adaptan al hardware detectado.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        );

        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            UrlInputCard(controller: controller),
            if (controller.metadata != null) ...<Widget>[
              const SizedBox(height: 16),
              MetadataPreviewCard(metadata: controller.metadata!),
            ],
            const SizedBox(height: 16),
            ExportOptionsCard(controller: controller),
          ],
        );

        final rightColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            HardwareSummaryCard(
              controller: controller,
              onOpenDiagnostics: onOpenHardware,
            ),
            const SizedBox(height: 16),
            TasksPanel(controller: controller),
          ],
        );

        final body = twoColumns
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 7, child: leftColumn),
                  const SizedBox(width: 20),
                  Expanded(flex: 5, child: rightColumn),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  leftColumn,
                  const SizedBox(height: 16),
                  rightColumn,
                ],
              );

        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  header,
                  const SizedBox(height: 16),
                  const ResponsibleUseNotice(compact: true),
                  const SizedBox(height: 16),
                  body,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
