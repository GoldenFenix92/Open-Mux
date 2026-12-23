import 'package:flutter/material.dart';

import '../../domain/entities/export_config.dart';
import '../../domain/entities/quality_option.dart';
import '../../../workspace/presentation/state/workspace_controller.dart';
import './quality_status_badge.dart';
import './render_quality_alert.dart';
import '../../../../core/widgets/section_card.dart';
import './web_render_quality_alert.dart';

/// Selección de formato de video/audio, matriz de calidad, alerta Web y botón de inicio.
class ExportOptionsCard extends StatelessWidget {
  const ExportOptionsCard({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final matrix = controller.qualityMatrix;

    return SectionCard(
      title: '2. Formato de salida',
      subtitle:
          'Elige el tipo de exportación y ajusta la calidad según el hardware detectado.',
      leadingIcon: Icons.tune_rounded,
      child: matrix == null
          ? _buildMatrixUnavailable(context)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SegmentedButton<ExportKind>(
                  segments: const <ButtonSegment<ExportKind>>[
                    ButtonSegment<ExportKind>(
                      value: ExportKind.video,
                      icon: Icon(Icons.movie_outlined),
                      label: Text('Video'),
                    ),
                    ButtonSegment<ExportKind>(
                      value: ExportKind.audio,
                      icon: Icon(Icons.audiotrack_outlined),
                      label: Text('Audio'),
                    ),
                  ],
                  selected: <ExportKind>{controller.exportKind},
                  onSelectionChanged: (selection) {
                    controller.selectExportKind(selection.first);
                  },
                ),
                const SizedBox(height: 18),
                if (controller.exportKind == ExportKind.video) ...<Widget>[
                  _QualityGroup(
                    title: 'Contenedor de video',
                    options: matrix.videoContainers,
                    selected: controller.selectedContainer,
                    onSelected: controller.selectVideoContainer,
                  ),
                  _QualityGroup(
                    title: 'Códec de video (H.264 hasta 1080p · VP9/AV1 para 4K/8K)',
                    options: matrix.videoCodecs,
                    selected: controller.selectedCodec,
                    onSelected: controller.selectVideoCodec,
                  ),
                  _QualityGroup(
                    title: 'Resolución de renderizado',
                    options: matrix.resolutions,
                    selected: controller.selectedResolution,
                    onSelected: controller.selectResolution,
                  ),
                  _QualityGroup(
                    title: 'Tasa de cuadros',
                    options: matrix.frameRates,
                    selected: controller.selectedFrameRate,
                    onSelected: controller.selectFrameRate,
                  ),
                ] else ...<Widget>[
                  _QualityGroup(
                    title: 'Formato de audio',
                    options: matrix.audioFormats,
                    selected: controller.selectedAudioFormat,
                    onSelected: controller.selectAudioFormat,
                  ),
                  _QualityGroup(
                    title: 'Bitrate de audio (kbps CBR)',
                    options: matrix.audioBitrates,
                    selected: controller.selectedAudioBitrate,
                    onSelected: controller.selectAudioBitrate,
                  ),
                  Text(
                    'MP3 CBR a 128/192/256/320 kbps, M4A (AAC) u Opus. '
                    'La extracción y codificación las realiza el motor/worker configurado.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                if (controller.activeWarnings.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 18),
                  if (controller.isWeb)
                    WebRenderQualityAlert(
                      warnings: controller.activeWarnings,
                      acknowledged: controller.warningAcknowledged,
                      onAcknowledgedChanged: controller.setWarningAcknowledged,
                    )
                  else
                    RenderQualityAlert(
                      warnings: controller.activeWarnings,
                      isWeb: false,
                      acknowledged: controller.warningAcknowledged,
                      onAcknowledgedChanged: controller.setWarningAcknowledged,
                    ),
                ],
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 12),
                _buildStartArea(context),
              ],
            ),
    );
  }

  Widget _buildMatrixUnavailable(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (controller.isLoadingHardware) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LinearProgressIndicator(),
          SizedBox(height: 10),
          Text('Calculando la matriz de calidades según tu hardware.'),
        ],
      );
    }
    if (controller.hardwareError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'No se pudo analizar el hardware: ${controller.hardwareError}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: controller.isLoadingHardware
                ? null
                : controller.refreshHardware,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Volver a analizar'),
          ),
        ],
      );
    }
    return const Text('Esperando el diagnóstico de hardware.');
  }

  Widget _buildStartArea(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final blockedReason = controller.startBlockedReason;
    final batchBlockedReason = controller.batchStartBlockedReason;
    final batchCount = controller.batchLinks.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            FilledButton.icon(
              key: const ValueKey('start-task-button'),
              onPressed: controller.canStartProcessing
                  ? () async {
                      final started = await controller
                          .startProcessingWithDialog(context);
                      if (!started || !context.mounted) return;
                      final message = controller.isDemoBackend
                          ? 'Tarea de demostración añadida a la cola.'
                          : 'Tarea añadida a la cola del motor.';
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(message)),
                        );
                    }
                  : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Iniciar tarea'),
            ),
            if (batchCount > 0)
              OutlinedButton.icon(
                key: const ValueKey('start-batch-button'),
                onPressed: controller.canStartBatch
                    ? () {
                        final started = controller.startBatchProcessing();
                        if (started) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  '$batchCount ${batchCount == 1 ? 'tarea añadida' : 'tareas añadidas'} a la cola.',
                                ),
                              ),
                            );
                        }
                      }
                    : null,
                icon: const Icon(Icons.playlist_play_rounded),
                label: Text(
                  'Procesar lote ($batchCount)',
                ),
              ),
            if (controller.isDemoBackend)
              Text(
                'Se simulará el progreso (modo demo).',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (batchCount > 0 && batchBlockedReason != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'Lote: $batchBlockedReason',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
        if (blockedReason != null) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  blockedReason,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (controller.actionError != null &&
            controller.actionError != blockedReason) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            controller.actionError!,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
        ],
      ],
    );
  }
}

class _QualityGroup extends StatelessWidget {
  const _QualityGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final List<EvaluatedQualityOption> options;
  final EvaluatedQualityOption? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final evaluated in options)
                _QualityChoiceChip(
                  evaluated: evaluated,
                  selected: selected?.option.id == evaluated.option.id,
                  onSelected: onSelected,
                ),
            ],
          ),
          if (selected != null) ...<Widget>[
            const SizedBox(height: 10),
            _SelectedOptionDetail(evaluated: selected!),
          ],
        ],
      ),
    );
  }
}

class _QualityChoiceChip extends StatelessWidget {
  const _QualityChoiceChip({
    required this.evaluated,
    required this.selected,
    required this.onSelected,
  });

  final EvaluatedQualityOption evaluated;
  final bool selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final option = evaluated.option;

    return Tooltip(
      message: evaluated.reason,
      child: ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!evaluated.enabled) ...<Widget>[
              Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
            ] else if (evaluated.requiresWarning) ...<Widget>[
              Icon(Icons.warning_amber_rounded, size: 15, color: scheme.tertiary),
              const SizedBox(width: 4),
            ],
            Text(option.label),
          ],
        ),
        selected: selected,
        onSelected: evaluated.enabled ? (_) => onSelected(option.id) : null,
      ),
    );
  }
}

class _SelectedOptionDetail extends StatelessWidget {
  const _SelectedOptionDetail({required this.evaluated});

  final EvaluatedQualityOption evaluated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final option = evaluated.option;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  '${option.label} · ${option.specification}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              QualityStatusBadge(
                enabled: evaluated.enabled,
                requiresWarning: evaluated.requiresWarning,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            evaluated.reason,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (evaluated.codecNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              evaluated.codecNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.primary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
