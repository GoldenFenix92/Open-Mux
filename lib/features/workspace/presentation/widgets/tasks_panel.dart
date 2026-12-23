import 'package:flutter/material.dart';

import '../../../media/domain/entities/processing_task.dart';
import '../state/workspace_controller.dart';
import '../../../../core/widgets/section_card.dart';

/// Panel de tareas con estado, progreso, error, reintento y acciones de salida.
class TasksPanel extends StatelessWidget {
  const TasksPanel({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tasks = controller.tasks;
    final active = controller.activeTaskCount;

    return SectionCard(
      title: 'Tareas',
      subtitle: tasks.isEmpty
          ? 'Aún no hay trabajos en cola.'
          : '$active ${active == 1 ? 'activa' : 'activas'} · ${tasks.length} en total',
      leadingIcon: Icons.list_alt_rounded,
      trailing: controller.hasFinishedTasks
          ? TextButton.icon(
              onPressed: controller.clearFinishedTasks,
              icon: const Icon(Icons.clear_all_rounded, size: 18),
              label: const Text('Limpiar'),
            )
          : null,
      child: tasks.isEmpty
          ? Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: <Widget>[
                  Icon(
                    Icons.inbox_outlined,
                    size: 34,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Inspecciona un enlace, elige un formato y pulsa «Iniciar tarea».',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var index = 0; index < tasks.length; index++) ...<Widget>[
                  _TaskCard(controller: controller, task: tasks[index]),
                  if (index != tasks.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.controller, required this.task});

  final WorkspaceController controller;
  final ProcessingTask task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColor = _statusColor(scheme, task.status);
    final progress = task.progress.clamp(0.0, 1.0).toDouble();
    final hasOutput =
        task.status == ProcessingTaskStatus.completed &&
        task.outputLocation != null;

    return Container(
      key: ValueKey<String>('task-${task.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _statusIcon(task.status),
                  color: statusColor,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      task.export.summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (task.status.isActive)
                IconButton(
                  tooltip: 'Cancelar tarea',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.cancelTask(task.id),
                  icon: Icon(Icons.stop_circle_outlined, color: scheme.error),
                )
              else
                IconButton(
                  tooltip: 'Quitar de la lista',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.removeTask(task.id),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  task.status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (task.isDemo) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Demo',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              if (task.engineName != null && !task.isDemo) ...<Widget>[
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      task.engineName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '${task.progressPercent}%',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: task.status == ProcessingTaskStatus.queued ? null : progress,
            minHeight: 6,
            borderRadius: BorderRadius.circular(999),
            color: statusColor,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
          const SizedBox(height: 8),
          Text(
            task.statusMessage,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          if (task.errorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      task.errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (task.status.canRetry) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: ValueKey<String>('retry-task-${task.id}'),
                onPressed: () => controller.retryTask(task.id),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('Reintentar'),
              ),
            ),
          ],
          if (hasOutput) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    task.isDemo ? 'Salida simulada' : 'Resultado',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    task.outputLocation!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      height: 1.35,
                    ),
                  ),
                  if (task.isDemo) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Modo demostración: no se generó ni descargó un archivo real.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: ValueKey<String>('download-task-${task.id}'),
                        onPressed: () =>
                            controller.downloadTaskOutput(task.id, context),
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: const Text('Descargar'),
                      ),
                      OutlinedButton.icon(
                        key: ValueKey<String>('copy-task-${task.id}'),
                        onPressed: () => controller.copyTaskOutput(task.id),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copiar'),
                      ),
                      OutlinedButton.icon(
                        key: ValueKey<String>('share-task-${task.id}'),
                        onPressed: () => controller.shareTaskOutput(task.id),
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Compartir'),
                      ),
                      if (hasOutput && !task.isDemo)
                        OutlinedButton.icon(
                          key: ValueKey<String>('open-location-${task.id}'),
                          onPressed: () => controller.openTaskLocation(task.id),
                          icon: const Icon(Icons.folder_open_rounded, size: 17),
                          label: const Text('Abrir ubicación'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static IconData _statusIcon(ProcessingTaskStatus status) => switch (status) {
    ProcessingTaskStatus.queued => Icons.schedule_rounded,
    ProcessingTaskStatus.analyzing => Icons.manage_search_rounded,
    ProcessingTaskStatus.processing => Icons.autorenew_rounded,
    ProcessingTaskStatus.completed => Icons.check_circle_outline_rounded,
    ProcessingTaskStatus.failed => Icons.error_outline_rounded,
    ProcessingTaskStatus.cancelled => Icons.cancel_outlined,
  };

  static Color _statusColor(ColorScheme scheme, ProcessingTaskStatus status) =>
      switch (status) {
        ProcessingTaskStatus.queued => scheme.onSurfaceVariant,
        ProcessingTaskStatus.analyzing => scheme.tertiary,
        ProcessingTaskStatus.processing => scheme.primary,
        ProcessingTaskStatus.completed => scheme.primary,
        ProcessingTaskStatus.failed => scheme.error,
        ProcessingTaskStatus.cancelled => scheme.onSurfaceVariant,
      };
}
