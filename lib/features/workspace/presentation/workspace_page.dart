import 'package:flutter/material.dart';

import './state/workspace_controller.dart';
import '../../media/presentation/widgets/export_options_card.dart';
import '../../hardware/presentation/widgets/hardware_summary_card.dart';
import '../../media/presentation/widgets/metadata_preview_card.dart';
import '../../../core/widgets/responsible_use_notice.dart';
import './widgets/tasks_panel.dart';
import './widgets/url_input_card.dart';

/// Pantalla principal de trabajo: enlace, metadatos, exportación y tareas.
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({
    super.key,
    required this.controller,
    required this.onOpenHardware,
    this.onOpenSettings,
  });

  final WorkspaceController controller;
  final VoidCallback onOpenHardware;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;
        final twoColumns = constraints.maxWidth >= 1180;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Descarga, convierte y renderiza',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Inspecciona un enlace, elige el formato de salida y supervisa el progreso de cada tarea. '
                        'Las opciones disponibles se adaptan al hardware detectado.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    SegmentedButton<bool>(
                      key: const ValueKey('workspace-mode-toggle'),
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.flash_on_rounded, size: 18),
                          label: Text('Estándar'),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.tune_rounded, size: 18),
                          label: Text('Avanzada'),
                        ),
                      ],
                      selected: <bool>{controller.isAdvancedMode},
                      onSelectionChanged: (selection) {
                        controller.setAdvancedMode(selection.first);
                      },
                    ),
                    if (onOpenSettings != null)
                      OutlinedButton.icon(
                        key: const ValueKey('open-settings-button'),
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Ajustes del motor'),
                      ),
                  ],
                ),
              ],
            ),
          ],
        );

        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            UrlInputCard(
              controller: controller,
              showBatchInput: controller.isAdvancedMode,
            ),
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
            if (controller.isAdvancedMode) ...<Widget>[
              HardwareSummaryCard(
                controller: controller,
                onOpenDiagnostics: onOpenHardware,
              ),
              const SizedBox(height: 16),
            ],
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
                  if (controller.actionError != null ||
                      controller.actionMessage != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _ActionFeedbackBanner(
                      error: controller.actionError,
                      message: controller.actionMessage,
                      onDismiss: controller.clearActionFeedback,
                    ),
                  ],
                  const SizedBox(height: 16),
                  body,
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActionFeedbackBanner extends StatelessWidget {
  const _ActionFeedbackBanner({
    required this.error,
    required this.message,
    required this.onDismiss,
  });

  final String? error;
  final String? message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isError = error != null;
    final background = isError
        ? scheme.errorContainer
        : scheme.secondaryContainer;
    final foreground = isError
        ? scheme.onErrorContainer
        : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 18,
            color: foreground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error ?? message!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar aviso',
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(Icons.close_rounded, size: 18, color: foreground),
          ),
        ],
      ),
    );
  }
}
