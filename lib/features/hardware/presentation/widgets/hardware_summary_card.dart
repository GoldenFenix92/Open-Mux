import 'package:flutter/material.dart';

import '../../domain/entities/hardware_profile.dart';
import '../../../workspace/presentation/state/workspace_controller.dart';
import './capability_level_badge.dart';
import '../../../../core/widgets/section_card.dart';

/// Resumen compacto del hardware detectado en la pantalla de trabajo.
class HardwareSummaryCard extends StatelessWidget {
  const HardwareSummaryCard({
    super.key,
    required this.controller,
    required this.onOpenDiagnostics,
  });

  final WorkspaceController controller;
  final VoidCallback onOpenDiagnostics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = controller.hardwareProfile;

    return SectionCard(
      title: 'Hardware detectado',
      subtitle: controller.isWeb
          ? 'Perfil web conservador (máximo nivel Alto).'
          : 'Recursos del dispositivo para habilitar calidades.',
      leadingIcon: Icons.memory_rounded,
      trailing: IconButton(
        tooltip: 'Volver a analizar',
        onPressed: controller.isLoadingHardware
            ? null
            : controller.refreshHardware,
        icon: controller.isLoadingHardware
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded),
      ),
      child: _buildBody(context, profile, theme, scheme),
    );
  }

  Widget _buildBody(
    BuildContext context,
    HardwareProfile? profile,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    if (profile == null && controller.isLoadingHardware) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LinearProgressIndicator(),
          SizedBox(height: 10),
          Text('Analizando recursos del sistema…'),
        ],
      );
    }

    if (profile == null && controller.hardwareError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'No se pudo completar el análisis: ${controller.hardwareError}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: controller.isLoadingHardware
                ? null
                : controller.refreshHardware,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      );
    }

    if (profile == null) {
      return const Text('Esperando diagnóstico de hardware…');
    }

    final viewportWidth = profile.viewportWidth;
    final viewportHeight = profile.viewportHeight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            CapabilityLevelBadge(level: profile.level, large: true),
            Chip(
              visualDensity: VisualDensity.compact,
              avatar: Icon(
                profile.isWeb ? Icons.public_rounded : Icons.devices_rounded,
                size: 16,
              ),
              label: Text(profile.platformLabel),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SummaryRow(icon: Icons.memory_outlined, text: profile.cpuLabel),
        const SizedBox(height: 8),
        _SummaryRow(icon: Icons.storage_rounded, text: profile.memoryLabel),
        if (viewportWidth != null && viewportHeight != null) ...<Widget>[
          const SizedBox(height: 8),
          _SummaryRow(
            icon: Icons.aspect_ratio_rounded,
            text:
                'Ventana $viewportWidth×$viewportHeight'
                '${profile.devicePixelRatio != null ? ' · DPR ${profile.devicePixelRatio!.toStringAsFixed(2)}' : ''}',
          ),
        ],
        if (profile.isWeb && profile.mediaCapabilities.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          _SummaryRow(
            icon: Icons.video_settings_outlined,
            text:
                '${profile.mediaCapabilities.length} capacidades de medios detectadas',
          ),
        ],
        if (profile.notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            profile.notes.first,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onOpenDiagnostics,
          icon: const Icon(Icons.insights_outlined),
          label: const Text('Ver diagnóstico completo'),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 17, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
          ),
        ),
      ],
    );
  }
}
