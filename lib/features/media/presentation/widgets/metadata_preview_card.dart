import 'package:flutter/material.dart';

import '../../../../core/utils/format_utils.dart';
import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/media_orientation.dart';
import '../../../../core/widgets/section_card.dart';

/// Vista previa de los metadatos obtenidos tras inspeccionar un enlace.
class MetadataPreviewCard extends StatelessWidget {
  const MetadataPreviewCard({super.key, required this.metadata});

  final MediaMetadata metadata;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final width = metadata.resolvedWidth;
    final height = metadata.resolvedHeight;
    final fps = metadata.resolvedFps;
    final detected = metadata.detectedOrientation;
    final metaChips = <Widget>[
      _MetaChip(
        icon: Icons.schedule_rounded,
        text: formatDuration(metadata.duration),
      ),
      if (metadata.platform != null && metadata.platform!.toLowerCase() != 'demo')
        _MetaChip(icon: Icons.public_rounded, text: metadata.platform!),
      if (width != null && height != null)
        _MetaChip(
          icon: Icons.aspect_ratio_rounded,
          text: '$width×$height · ${detected.label} (${detected.aspectLabel})',
        ),
      if (fps != null)
        _MetaChip(icon: Icons.speed_rounded, text: '$fps fps'),
      if (metadata.audioTrackCount != null)
        _MetaChip(
          icon: Icons.audiotrack_rounded,
          text:
              '${metadata.audioTrackCount} ${metadata.audioTrackCount == 1 ? 'pista de audio' : 'pistas de audio'}',
        ),
    ];

    return SectionCard(
      title: 'Contenido detectado',
      subtitle: 'Metadatos básicos devueltos por el backend.',
      leadingIcon: Icons.preview_rounded,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 500;
          final thumbnail = _Thumbnail(
            url: metadata.thumbnailUrl,
            compact: compact,
          );
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                metadata.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              if (metadata.author != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  metadata.author!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (metaChips.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: metaChips,
                ),
              ],
              if (metadata.availableFormats.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  'Formatos disponibles reportados',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final format in metadata.availableFormats)
                      _FormatChip(format: format),
                  ],
                ),
              ],
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                thumbnail,
                const SizedBox(height: 12),
                info,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              thumbnail,
              const SizedBox(width: 16),
              Expanded(child: info),
            ],
          );
        },
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.url, required this.compact});

  final String? url;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final raw = url;
    final parsed = raw == null ? null : Uri.tryParse(raw);
    final isValidUrl = parsed != null &&
        (parsed.scheme == 'http' || parsed.scheme == 'https');

    final placeholder = Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.movie_outlined,
        size: 36,
        color: scheme.onSurfaceVariant,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: compact ? double.infinity : 144,
        height: compact ? 150 : 92,
        child: isValidUrl
            ? Image.network(
                raw!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => placeholder,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return placeholder;
                },
              )
            : placeholder,
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: scheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(text, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({required this.format});

  final MediaFormatOption format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final specs = <String>[
      if (format.width != null && format.height != null)
        '${format.width}×${format.height}',
      if (format.fps != null) '${format.fps} fps',
      if (format.bitrateKbps != null) '${format.bitrateKbps} kbps',
      if (format.extension != null) '.${format.extension}',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            format.isAudioOnly
                ? Icons.audiotrack_rounded
                : Icons.videocam_outlined,
            size: 15,
            color: scheme.primary,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              specs.isEmpty ? format.label : '${format.label} ($specs)',
              style: theme.textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
