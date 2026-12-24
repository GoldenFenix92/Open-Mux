import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/media_orientation.dart';
import 'package:open_mux/features/media/domain/entities/output_catalog.dart';
import 'package:open_mux/features/media/domain/services/quality_matrix_builder.dart';
import 'package:open_mux/features/media/domain/services/smart_preset_builder.dart';

import '../helpers/test_doubles.dart';

void main() {
  const builder = SmartPresetBuilder();
  const matrixBuilder = QualityMatrixBuilder();

  MediaMetadata verticalMetadata({
    int width = 1080,
    int height = 1920,
    int fps = 60,
  }) {
    return MediaMetadata(
      title: 'Vertical',
      originalWidth: width,
      originalHeight: height,
      originalFps: fps,
      audioTrackCount: 2,
      availableFormats: <MediaFormatOption>[
        const MediaFormatOption(
          id: 'v1080',
          label: '1080p',
          extension: 'mp4',
          width: 1080,
          height: 1920,
          fps: 60,
        ),
        const MediaFormatOption(
          id: 'a1',
          label: 'Audio',
          extension: 'm4a',
          isAudioOnly: true,
          bitrateKbps: 128,
        ),
      ],
    );
  }

  test('preselecciona configuración idónea y detecta orientación vertical', () {
    final profile = ioProfile(HardwareCapabilityLevel.high);
    final preset = builder.build(
      profile: profile,
      matrix: matrixBuilder.build(profile),
      metadata: verticalMetadata(),
    );

    expect(preset, isNotNull);
    expect(preset!.containerId, OutputCatalog.idMp4);
    expect(preset.codecId, OutputCatalog.idH264);
    expect(preset.resolutionId, OutputCatalog.id1080p);
    expect(preset.frameRateId, OutputCatalog.id60fps);
    expect(preset.audioFormatId, OutputCatalog.idMp3);
    expect(preset.audioBitrateId, OutputCatalog.id192kbps);
    expect(preset.detectedOrientation, DetectedOrientation.portrait);
    expect(preset.orientation, OutputOrientation.original);
    expect(preset.exportKind, ExportKind.video);
    expect(preset.recommendedIds, contains(OutputCatalog.id1080p));
    expect(preset.summary, contains('MP4'));
    expect(preset.summary, contains('1080p'));
    expect(preset.notes.join(' '), contains('Vertical'));
    expect(preset.notes.join(' '), contains('1080×1920'));
    expect(preset.notes.join(' '), contains('Pistas de audio'));
  });

  test(
    'limita la resolución a la del origen y no supera los FPS declarados',
    () {
      final profile = ioProfile(HardwareCapabilityLevel.extreme);
      final metadata = verticalMetadata(width: 1280, height: 720, fps: 30);
      final preset = builder.build(
        profile: profile,
        matrix: matrixBuilder.build(profile),
        metadata: metadata,
      );

      expect(preset, isNotNull);
      expect(preset!.resolutionId, OutputCatalog.id720p);
      expect(preset.frameRateId, OutputCatalog.id30fps);
      expect(preset.summary, contains('720p'));
    },
  );

  test('en Web evita opciones con advertencia de renderizado', () {
    final profile = webProfile(HardwareCapabilityLevel.high);
    final matrix = matrixBuilder.build(profile);
    final preset = builder.build(
      profile: profile,
      matrix: matrix,
      metadata: verticalMetadata(),
    );

    expect(preset, isNotNull);
    expect(preset!.resolutionId, OutputCatalog.id720p);
    expect(preset.frameRateId, OutputCatalog.id30fps);
    expect(preset.codecId, OutputCatalog.idH264);
    expect(preset.containerId, OutputCatalog.idMp4);
    final selectedIds = <String>{
      preset.containerId,
      preset.codecId,
      preset.resolutionId,
      preset.frameRateId,
      preset.audioFormatId,
      preset.audioBitrateId,
    };
    for (final option in <dynamic>[
      ...matrix.videoContainers,
      ...matrix.videoCodecs,
      ...matrix.resolutions,
      ...matrix.frameRates,
      ...matrix.audioFormats,
      ...matrix.audioBitrates,
    ]) {
      final id = option.option.id as String;
      if (selectedIds.contains(id)) {
        expect(
          option.requiresWarning,
          isFalse,
          reason: 'La opción $id no debe advertir',
        );
      }
    }
    expect(preset.notes.join(' '), contains('Perfil Web'));
  });

  test('contenido solo de audio preselecciona exportación de audio', () {
    final profile = ioProfile(HardwareCapabilityLevel.medium);
    final metadata = MediaMetadata(
      title: 'Podcast',
      availableFormats: const <MediaFormatOption>[
        MediaFormatOption(
          id: 'a1',
          label: 'Audio',
          extension: 'm4a',
          isAudioOnly: true,
          bitrateKbps: 128,
        ),
      ],
    );
    final preset = builder.build(
      profile: profile,
      matrix: matrixBuilder.build(profile),
      metadata: metadata,
    );

    expect(preset, isNotNull);
    expect(preset!.exportKind, ExportKind.audio);
    expect(preset.audioFormatId, OutputCatalog.idMp3);
    expect(preset.audioBitrateId, OutputCatalog.id192kbps);
    expect(preset.summary, startsWith('Audio MP3'));
    expect(metadata.hasVideo, isFalse);
  });
}
