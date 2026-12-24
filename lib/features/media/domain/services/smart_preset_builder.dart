import '../../../hardware/domain/entities/hardware_profile.dart';
import '../entities/export_config.dart';
import '../entities/media_metadata.dart';
import '../entities/media_orientation.dart';
import '../entities/output_catalog.dart';
import '../entities/output_quality_matrix.dart';
import '../entities/quality_option.dart';

/// Preset inteligente calculado al inspeccionar un enlace.
///
/// Cruza los metadatos del contenido (resolución/FPS/orientación) con la
/// matriz de hardware para preseleccionar la configuración más adecuada sin
/// activar advertencias innecesarias. El usuario puede sobrescribirla después.
class SmartPreset {
  const SmartPreset({
    required this.containerId,
    required this.codecId,
    required this.resolutionId,
    required this.frameRateId,
    required this.audioFormatId,
    required this.audioBitrateId,
    required this.detectedOrientation,
    required this.orientation,
    required this.recommendedIds,
    required this.summary,
    this.exportKind = ExportKind.video,
    this.notes = const <String>[],
  });

  final String containerId;
  final String codecId;
  final String resolutionId;
  final String frameRateId;
  final String audioFormatId;
  final String audioBitrateId;
  final DetectedOrientation detectedOrientation;
  final OutputOrientation orientation;
  final ExportKind exportKind;

  /// Identificadores de opciones marcadas como recomendadas en la interfaz.
  final Set<String> recommendedIds;

  final String summary;
  final List<String> notes;
}

class SmartPresetBuilder {
  const SmartPresetBuilder();

  SmartPreset? build({
    required HardwareProfile profile,
    required OutputQualityMatrix matrix,
    required MediaMetadata metadata,
  }) {
    final sourceHeight = metadata.resolvedHeight;
    final sourceFps = metadata.resolvedFps;
    final detected = metadata.detectedOrientation;

    final resolution = _pickResolution(matrix, sourceHeight);
    if (resolution == null) return null;
    final frameRate = _pickFrameRate(matrix, sourceFps ?? 30);
    if (frameRate == null) return null;
    final codec = _pickCodec(matrix, resolution);
    final container = _pickContainer(matrix, codec);
    if (codec == null || container == null) return null;
    final audioFormat = _pickAudioFormat(matrix);
    if (audioFormat == null) return null;
    final audioBitrate = _pickAudioBitrate(matrix);
    if (audioBitrate == null) return null;

    final exportKind = metadata.hasVideo ? ExportKind.video : ExportKind.audio;
    final notes = <String>[
      if (metadata.resolvedWidth != null && metadata.resolvedHeight != null)
        'Orientación detectada: ${detected.label} '
            '(${detected.aspectLabel}, ${metadata.resolvedWidth}×${metadata.resolvedHeight}).',
    ];
    final height = resolution.option.height;
    if (sourceHeight != null && height != null && height != sourceHeight) {
      final action = height < sourceHeight ? 'inferior' : 'superior';
      notes.add(
        'El video de origen es $sourceHeight p; se preseleccionó ${resolution.option.label} '
        '($action al original) para equilibrar calidad y hardware detectado.',
      );
    }
    if (resolution.requiresWarning) {
      notes.add(
        'La resolución preseleccionada requiere confirmación por el perfil de hardware; '
        'puedes elegir una más ligera antes de iniciar.',
      );
    }
    if (sourceFps != null && frameRate.option.fps != sourceFps) {
      notes.add(
        'El origen declara $sourceFps fps; se recomienda ${frameRate.option.label} '
        'según el hardware detectado.',
      );
    }
    if (profile.isWeb) {
      notes.add(
        'Perfil Web: se evitó cualquier opción que exija advertencia de renderizado en el navegador.',
      );
    }
    if (metadata.audioTrackCount != null) {
      notes.add(
        'Pistas de audio reportadas: ${metadata.audioTrackCount}. '
        'Audio preseleccionado: ${audioFormat.option.label} ${audioBitrate.option.label}.',
      );
    }

    final summary = exportKind == ExportKind.video
        ? '${container.option.label} · ${codec.option.label} · ${resolution.option.label} · '
              '${frameRate.option.label} · Audio ${audioFormat.option.label} ${audioBitrate.option.label}'
        : 'Audio ${audioFormat.option.label} · ${audioBitrate.option.label}';
    final recommended = <String>{
      container.option.id,
      codec.option.id,
      resolution.option.id,
      frameRate.option.id,
      audioFormat.option.id,
      audioBitrate.option.id,
    };

    return SmartPreset(
      containerId: container.option.id,
      codecId: codec.option.id,
      resolutionId: resolution.option.id,
      frameRateId: frameRate.option.id,
      audioFormatId: audioFormat.option.id,
      audioBitrateId: audioBitrate.option.id,
      detectedOrientation: detected,
      orientation: OutputOrientation.original,
      exportKind: exportKind,
      recommendedIds: Set<String>.unmodifiable(recommended),
      summary: summary,
      notes: List<String>.unmodifiable(notes),
    );
  }

  EvaluatedQualityOption? _pickResolution(
    OutputQualityMatrix matrix,
    int? sourceHeight,
  ) {
    final enabled = matrix.resolutions.where((item) => item.enabled).toList();
    if (enabled.isEmpty) return null;
    final safe = enabled.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : enabled;

    if (sourceHeight != null && sourceHeight > 0) {
      final notAbove = pool
          .where((item) => (item.option.height ?? 0) <= sourceHeight)
          .toList();
      if (notAbove.isNotEmpty) {
        notAbove.sort(
          (a, b) => (b.option.height ?? 0).compareTo(a.option.height ?? 0),
        );
        return notAbove.first;
      }
      // El origen es más pequeño que la opción mínima del catálogo: no escalar
      // si existe una opción razonable; se elige la menor disponible.
      pool.sort(
        (a, b) => (a.option.height ?? 0).compareTo(b.option.height ?? 0),
      );
      return pool.first;
    }
    pool.sort((a, b) => (b.option.height ?? 0).compareTo(a.option.height ?? 0));
    return pool.first;
  }

  EvaluatedQualityOption? _pickFrameRate(
    OutputQualityMatrix matrix,
    int sourceFps,
  ) {
    final enabled = matrix.frameRates.where((item) => item.enabled).toList();
    if (enabled.isEmpty) return null;
    final safe = enabled.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : enabled;
    final notAbove = pool
        .where(
          (item) =>
              (item.option.fps ?? 0) <= sourceFps && (item.option.fps ?? 0) > 0,
        )
        .toList();
    if (notAbove.isNotEmpty) {
      notAbove.sort((a, b) => (b.option.fps ?? 0).compareTo(a.option.fps ?? 0));
      return notAbove.first;
    }
    pool.sort((a, b) => (a.option.fps ?? 0).compareTo(b.option.fps ?? 0));
    return pool.first;
  }

  EvaluatedQualityOption? _pickCodec(
    OutputQualityMatrix matrix,
    EvaluatedQualityOption resolution,
  ) {
    final height = resolution.option.height ?? 1080;
    final preference = height > 1080
        ? const <String>[
            OutputCatalog.idVp9,
            OutputCatalog.idAv1,
            OutputCatalog.idH264,
          ]
        : const <String>[
            OutputCatalog.idH264,
            OutputCatalog.idVp9,
            OutputCatalog.idAv1,
          ];
    final enabled = matrix.videoCodecs.where((item) => item.enabled).toList();
    if (enabled.isEmpty) return null;
    final safe = enabled.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : enabled;
    for (final id in preference) {
      for (final candidate in pool) {
        if (candidate.option.id == id) {
          final container = _pickContainer(matrix, candidate);
          if (container != null) return candidate;
        }
      }
    }
    return pool.first;
  }

  EvaluatedQualityOption? _pickContainer(
    OutputQualityMatrix matrix,
    EvaluatedQualityOption? codec,
  ) {
    if (codec == null) return null;
    final videoCodec = codec.option.videoCodec!;
    final compatible = matrix.videoContainers
        .where(
          (item) =>
              item.enabled &&
              OutputCatalog.isContainerCompatible(
                item.option.container!,
                videoCodec,
              ),
        )
        .toList();
    if (compatible.isEmpty) return null;
    final preference = switch (videoCodec) {
      VideoCodec.h264 => const <String>[
        OutputCatalog.idMp4,
        OutputCatalog.idMkv,
        OutputCatalog.idMov,
      ],
      VideoCodec.vp9 => const <String>[
        OutputCatalog.idWebm,
        OutputCatalog.idMkv,
      ],
      VideoCodec.av1 => const <String>[
        OutputCatalog.idMp4,
        OutputCatalog.idWebm,
        OutputCatalog.idMkv,
      ],
    };
    final safe = compatible.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : compatible;
    for (final id in preference) {
      for (final candidate in pool) {
        if (candidate.option.id == id) return candidate;
      }
    }
    return pool.first;
  }

  EvaluatedQualityOption? _pickAudioFormat(OutputQualityMatrix matrix) {
    final enabled = matrix.audioFormats.where((item) => item.enabled).toList();
    if (enabled.isEmpty) return null;
    final safe = enabled.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : enabled;
    for (final id in const <String>[
      OutputCatalog.idMp3,
      OutputCatalog.idM4a,
      OutputCatalog.idOpus,
    ]) {
      for (final candidate in pool) {
        if (candidate.option.id == id) return candidate;
      }
    }
    return pool.first;
  }

  EvaluatedQualityOption? _pickAudioBitrate(OutputQualityMatrix matrix) {
    final enabled = matrix.audioBitrates.where((item) => item.enabled).toList();
    if (enabled.isEmpty) return null;
    final safe = enabled.where((item) => !item.requiresWarning).toList();
    final pool = safe.isNotEmpty ? safe : enabled;
    for (final id in const <String>[
      OutputCatalog.id192kbps,
      OutputCatalog.id128kbps,
      OutputCatalog.id256kbps,
      OutputCatalog.id320kbps,
    ]) {
      for (final candidate in pool) {
        if (candidate.option.id == id) return candidate;
      }
    }
    return pool.first;
  }
}
