import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/media_orientation.dart';
import 'package:open_mux/features/media/domain/entities/output_catalog.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';

void main() {
  group('Detección de orientación', () {
    test('clasifica dimensiones horizontales, verticales y cuadradas', () {
      expect(detectMediaOrientation(1920, 1080), DetectedOrientation.landscape);
      expect(detectMediaOrientation(1080, 1920), DetectedOrientation.portrait);
      expect(detectMediaOrientation(1080, 1080), DetectedOrientation.square);
    });

    test('sin dimensiones válidas usa horizontal como valor seguro', () {
      expect(detectMediaOrientation(null, null), DetectedOrientation.landscape);
      expect(detectMediaOrientation(0, 1080), DetectedOrientation.landscape);
      expect(detectMediaOrientation(-10, 20), DetectedOrientation.landscape);
    });

    test('etiquetas legibles en español', () {
      expect(DetectedOrientation.portrait.label, 'Vertical');
      expect(DetectedOrientation.portrait.aspectLabel, '9:16');
      expect(OutputOrientation.landscape.label, contains('Horizontal'));
      expect(OutputOrientationX.fromId('portrait'), OutputOrientation.portrait);
      expect(
        OutputOrientationX.fromId('desconocida'),
        OutputOrientation.original,
      );
    });
  });

  group('Orientación de salida y exportación', () {
    test('original y auto conservan el encuadre sin relleno', () {
      expect(OutputOrientation.original.isForced, isFalse);
      expect(OutputOrientation.auto.isForced, isFalse);
      expect(
        OutputOrientation.original.effectFor(DetectedOrientation.portrait),
        contains('Sin recorte ni relleno'),
      );
      expect(
        OutputOrientation.auto.effectFor(DetectedOrientation.landscape),
        contains('Sin recorte ni relleno'),
      );
    });

    test('forzar orientación distinta al origen aplica relleno (pad)', () {
      final portraitToLandscape = VideoExportConfiguration(
        container: VideoContainer.mp4,
        codec: VideoCodec.h264,
        resolution: OutputCatalog.resolutions.firstWhere(
          (option) => option.id == OutputCatalog.id720p,
        ),
        frameRate: OutputCatalog.frameRates.first,
        orientation: OutputOrientation.landscape,
        sourceWidth: 1080,
        sourceHeight: 1920,
      );
      expect(
        portraitToLandscape.detectedOrientation,
        DetectedOrientation.portrait,
      );
      expect(portraitToLandscape.appliesPadding, isTrue);
      expect(portraitToLandscape.orientationEffect, contains('relleno (pad)'));
      expect(portraitToLandscape.summary, contains('Horizontal'));
      expect(portraitToLandscape.summary, contains('relleno (pad)'));

      final sameOrientation = VideoExportConfiguration(
        container: VideoContainer.mp4,
        codec: VideoCodec.h264,
        resolution: portraitToLandscape.resolution,
        frameRate: portraitToLandscape.frameRate,
        orientation: OutputOrientation.landscape,
        sourceWidth: 1920,
        sourceHeight: 1080,
      );
      expect(sameOrientation.appliesPadding, isFalse);
      expect(sameOrientation.orientationEffect, contains('sin relleno'));
    });

    test('la configuración serializa y restaura orientación y dimensiones', () {
      final config = VideoExportConfiguration(
        container: VideoContainer.webm,
        codec: VideoCodec.vp9,
        resolution: OutputCatalog.resolutions.firstWhere(
          (option) => option.id == OutputCatalog.id1080p,
        ),
        frameRate: OutputCatalog.frameRates.firstWhere(
          (option) => option.id == OutputCatalog.id60fps,
        ),
        orientation: OutputOrientation.portrait,
        sourceWidth: 1920,
        sourceHeight: 1080,
      );
      final json = config.toJson();
      expect(json['orientation'], 'portrait');
      expect(json['source_width'], 1920);
      expect(json['source_height'], 1080);

      final restored =
          ExportConfiguration.fromJson(Map<String, dynamic>.from(json))
              as VideoExportConfiguration;
      expect(restored.orientation, OutputOrientation.portrait);
      expect(restored.sourceWidth, 1920);
      expect(restored.sourceHeight, 1080);
      expect(restored.appliesPadding, isTrue);
      expect(restored.resolution.id, OutputCatalog.id1080p);
      expect(restored.frameRate.id, OutputCatalog.id60fps);
    });

    test('cada orientación forzada describe su transformación', () {
      expect(
        OutputOrientation.portrait.effectFor(DetectedOrientation.landscape),
        contains('relleno (pad)'),
      );
      expect(
        OutputOrientation.square.effectFor(DetectedOrientation.portrait),
        contains('relleno (pad)'),
      );
      expect(
        OutputOrientation.square.effectFor(DetectedOrientation.square),
        contains('sin relleno'),
      );
    });
  });
}
