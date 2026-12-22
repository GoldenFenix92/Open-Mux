import 'package:flutter/material.dart';

import '../../domain/entities/hardware_profile.dart';
import './capability_level_badge.dart';
import '../../../../core/widgets/section_card.dart';

/// Diagnóstico detallado del hardware/navegador detectado.
class HardwareDiagnosticCard extends StatelessWidget {
  const HardwareDiagnosticCard({super.key, required this.profile});

  final HardwareProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final viewportWidth = profile.viewportWidth;
    final viewportHeight = profile.viewportHeight;

    final tiles = <_DiagnosticTileData>[
      _DiagnosticTileData(
        label: 'Nivel de capacidad',
        value: profile.level.label,
        icon: Icons.speed_rounded,
      ),
      _DiagnosticTileData(
        label: 'Entorno',
        value: profile.platformLabel,
        icon: Icons.devices_outlined,
      ),
      _DiagnosticTileData(
        label: 'CPU',
        value: profile.cpuLabel,
        icon: Icons.memory_outlined,
      ),
      _DiagnosticTileData(
        label: 'Memoria RAM',
        value: profile.memoryLabel,
        icon: Icons.storage_rounded,
      ),
      if (profile.operatingSystem != null)
        _DiagnosticTileData(
          label: 'Sistema operativo',
          value: profile.operatingSystem!,
          icon: Icons.computer_outlined,
        ),
      if (profile.architecture != null)
        _DiagnosticTileData(
          label: 'Arquitectura',
          value: profile.architecture!,
          icon: Icons.developer_board_outlined,
        ),
      if (viewportWidth != null && viewportHeight != null)
        _DiagnosticTileData(
          label: 'Ventana / viewport',
          value: '$viewportWidth × $viewportHeight px',
          icon: Icons.aspect_ratio_rounded,
        ),
      if (profile.devicePixelRatio != null)
        _DiagnosticTileData(
          label: 'Densidad de píxeles',
          value: 'DPR ${profile.devicePixelRatio!.toStringAsFixed(2)}',
          icon: Icons.zoom_in_rounded,
        ),
    ];

    return SectionCard(
      title: 'Diagnóstico de hardware detectado',
      subtitle: 'Datos usados para calcular la matriz de calidades de salida.',
      leadingIcon: Icons.analytics_outlined,
      trailing: CapabilityLevelBadge(level: profile.level, large: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760
                  ? 3
                  : constraints.maxWidth >= 440
                  ? 2
                  : 1;
              final spacing = 12.0;
              final width =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: <Widget>[
                  for (final tile in tiles)
                    SizedBox(
                      width: width,
                      child: _DiagnosticTile(data: tile),
                    ),
                ],
              );
            },
          ),
          if (profile.codecsProbed ||
              profile.supportedVideoCodecs.isNotEmpty ||
              profile.supportedAudioCodecs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              'Códecs detectados',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final codec in profile.supportedVideoCodecs)
                  _CodecChip(label: 'Video: $codec'),
                for (final codec in profile.supportedAudioCodecs)
                  _CodecChip(label: 'Audio: $codec'),
                if (profile.supportedVideoCodecs.isEmpty &&
                    profile.supportedAudioCodecs.isEmpty)
                  _CodecChip(label: 'No se detectaron codificadores locales'),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Recomendaciones de códecs',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final recommendation in profile.codecRecommendations)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.circle,
                      size: 5,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      recommendation,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (profile.mediaCapabilities.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              'Capacidades de medios del navegador',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final capability in profile.mediaCapabilities)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      capability,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ] else if (profile.isWeb) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              'Capacidades de medios del navegador',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'El navegador no reportó capacidades nativas (MediaRecorder/MediaSource/HTMLVideo). '
              'El renderizado local sería muy limitado; se recomienda usar un worker externo.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (profile.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            Text(
              'Notas del análisis',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final note in profile.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Icon(
                        Icons.circle,
                        size: 5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Escala de capacidad: Baja (menos de 4 núcleos o 8 GB), Media (≥ 4 núcleos y ≥ 8 GB), '
              'Alta (≥ 8 núcleos y ≥ 16 GB) y Extrema (≥ 16 núcleos y ≥ 32 GB). '
              'En Web el nivel máximo es Alta; si navigator.deviceMemory no existe se asumen 4 GB. '
              'Si la RAM disponible cae por debajo de 1 GB se degrada un nivel.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodecChip extends StatelessWidget {
  const _CodecChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _DiagnosticTileData {
  const _DiagnosticTileData({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}

class _DiagnosticTile extends StatelessWidget {
  const _DiagnosticTile({required this.data});

  final _DiagnosticTileData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(data.icon, size: 19, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  data.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
