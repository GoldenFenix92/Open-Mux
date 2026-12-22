import 'package:flutter/material.dart';

import '../../../media/domain/entities/output_quality_matrix.dart';
import '../../../media/domain/entities/quality_option.dart';
import '../../../media/presentation/widgets/quality_status_badge.dart';
import '../../../../core/widgets/section_card.dart';

/// Visualización completa de la matriz de calidades evaluada.
class QualityMatrixView extends StatelessWidget {
  const QualityMatrixView({super.key, required this.matrix});

  final OutputQualityMatrix matrix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SectionCard(
      title: 'Matriz de calidades de salida',
      subtitle:
          'Cada opción indica si está habilitada, si requiere advertencia y el motivo técnico.',
      leadingIcon: Icons.grid_view_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Las opciones bloqueadas no se pueden seleccionar. Las marcadas con advertencia exigen '
            'confirmación consciente antes de iniciar la tarea.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _MatrixGroup(title: 'Contenedores de video', options: matrix.videoContainers),
          _MatrixGroup(
            title: 'Códecs de video',
            options: matrix.videoCodecs,
          ),
          _MatrixGroup(
            title: 'Resoluciones de video',
            options: matrix.resolutions,
          ),
          _MatrixGroup(
            title: 'Tasas de cuadros',
            options: matrix.frameRates,
          ),
          _MatrixGroup(
            title: 'Formatos de audio',
            options: matrix.audioFormats,
          ),
          _MatrixGroup(
            title: 'Bitrates de audio',
            options: matrix.audioBitrates,
          ),
        ],
      ),
    );
  }
}

class _MatrixGroup extends StatelessWidget {
  const _MatrixGroup({required this.title, required this.options});

  final String title;
  final List<EvaluatedQualityOption> options;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final evaluated in options)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              evaluated.option.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              evaluated.option.specification,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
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
                    const SizedBox(height: 4),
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
            ),
        ],
      ),
    );
  }
}
