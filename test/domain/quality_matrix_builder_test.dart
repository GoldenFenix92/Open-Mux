import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/output_catalog.dart';
import 'package:open_mux/features/media/domain/entities/output_quality_matrix.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';
import 'package:open_mux/features/media/domain/services/quality_matrix_builder.dart';

import '../helpers/test_doubles.dart';

void main() {
  const builder = QualityMatrixBuilder();

  void expectDecision(
    OutputQualityMatrix matrix,
    EvaluatedQualityOption? option, {
    required bool enabled,
    required bool warning,
    required String reasonContains,
  }) {
    expect(option, isNotNull);
    expect(option!.enabled, enabled, reason: option.option.id);
    expect(option.requiresWarning, warning, reason: option.option.id);
    expect(option.reason, isNotEmpty, reason: option.option.id);
    expect(
      option.reason.toLowerCase(),
      contains(reasonContains.toLowerCase()),
      reason: '${option.option.id}: ${option.reason}',
    );
    if (!enabled) {
      expect(option.requiresWarning, isFalse);
    }
  }

  test(
    'todas las opciones evaluadas exponen enabled, requiresWarning y reason',
    () {
      final profiles = <HardwareProfile>[
        ioProfile(HardwareCapabilityLevel.low),
        ioProfile(HardwareCapabilityLevel.medium),
        ioProfile(HardwareCapabilityLevel.high),
        ioProfile(HardwareCapabilityLevel.extreme),
        ioProfile(
          HardwareCapabilityLevel.high,
          kind: HardwarePlatformKind.mobile,
        ),
        webProfile(HardwareCapabilityLevel.low),
        webProfile(HardwareCapabilityLevel.medium),
        webProfile(HardwareCapabilityLevel.high),
      ];

      for (final profile in profiles) {
        final matrix = builder.build(profile);
        expect(matrix.allOptions.length, 24);
        for (final option in matrix.allOptions) {
          expect(option.reason.trim(), isNotEmpty);
          if (!option.enabled) {
            expect(option.requiresWarning, isFalse);
          }
        }
      }
    },
  );

  group('Escritorio/móvil', () {
    test(
      'perfil bajo: 480p/30fps/MP3 192 sin advertencia; 720p y 320 kbps advierten',
      () {
        final matrix = builder.build(ioProfile(HardwareCapabilityLevel.low));

        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id360p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id480p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id720p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1080p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id2160p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id4320p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );

        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id30fps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id60fps),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id120fps),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );

        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id128kbps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id192kbps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id256kbps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id320kbps),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );

        // En escritorio/MV los contenedores no están limitados por el perfil.
        for (final container in matrix.videoContainers) {
          expect(container.enabled, isTrue);
          expect(container.requiresWarning, isFalse);
        }
      },
    );

    test(
      'perfil medio: 1080p y 60 fps advierten; 2K/4K/8K y 120 fps bloqueados',
      () {
        final matrix = builder.build(ioProfile(HardwareCapabilityLevel.medium));

        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id720p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1080p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1440p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id2160p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id4320p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );

        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id30fps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id60fps),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id120fps),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id320kbps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
      },
    );

    test(
      'perfil alto: 2K/4K/8K y 120 fps habilitados con advertencia; 1080p y 60 fps sin advertencia',
      () {
        final matrix = builder.build(ioProfile(HardwareCapabilityLevel.high));

        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1080p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1440p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id2160p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id4320p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );

        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id60fps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id120fps),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
      },
    );

    test('perfil extremo: 8K y 120 fps habilitados sin advertencia', () {
      final matrix = builder.build(ioProfile(HardwareCapabilityLevel.extreme));

      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id1440p),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id2160p),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id4320p),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
      expectDecision(
        matrix,
        matrix.frameRateById(OutputCatalog.id120fps),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
    });
  });

  group('Web (perfil conservador)', () {
    test(
      'perfil alto Web: 1080p/2K/4K, 60 fps, MKV/MOV y 320 kbps advierten; 8K y 120 fps bloqueados',
      () {
        final matrix = builder.build(webProfile(HardwareCapabilityLevel.high));

        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id360p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id720p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1080p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1440p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id2160p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id4320p),
          enabled: false,
          warning: false,
          reasonContains: '8K',
        );

        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id30fps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id60fps),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id120fps),
          enabled: false,
          warning: false,
          reasonContains: '120 fps',
        );

        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id320kbps),
          enabled: true,
          warning: true,
          reasonContains: 'Web',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id256kbps),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );

        expectDecision(
          matrix,
          matrix.containerById(OutputCatalog.idMp4),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.containerById(OutputCatalog.idWebm),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.containerById(OutputCatalog.idMkv),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.containerById(OutputCatalog.idMov),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
      },
    );

    test(
      'perfil medio Web: 1080p y 60 fps advierten, 2K/4K/8K/120 fps bloqueados',
      () {
        final matrix = builder.build(
          webProfile(HardwareCapabilityLevel.medium),
        );

        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id720p),
          enabled: true,
          warning: false,
          reasonContains: 'Habilitada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1080p),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id1440p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.resolutionById(OutputCatalog.id2160p),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id60fps),
          enabled: true,
          warning: true,
          reasonContains: 'advertencia',
        );
        expectDecision(
          matrix,
          matrix.frameRateById(OutputCatalog.id120fps),
          enabled: false,
          warning: false,
          reasonContains: 'Bloqueada',
        );
        expectDecision(
          matrix,
          matrix.mp3BitrateById(OutputCatalog.id320kbps),
          enabled: true,
          warning: true,
          reasonContains: 'Web',
        );
      },
    );

    test('perfil bajo Web: 720p advierte, 1080p/60 fps bloqueados', () {
      final matrix = builder.build(webProfile(HardwareCapabilityLevel.low));

      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id480p),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id720p),
        enabled: true,
        warning: true,
        reasonContains: 'advertencia',
      );
      expectDecision(
        matrix,
        matrix.resolutionById(OutputCatalog.id1080p),
        enabled: false,
        warning: false,
        reasonContains: 'Bloqueada',
      );
      expectDecision(
        matrix,
        matrix.frameRateById(OutputCatalog.id30fps),
        enabled: true,
        warning: false,
        reasonContains: 'Habilitada',
      );
      expectDecision(
        matrix,
        matrix.frameRateById(OutputCatalog.id60fps),
        enabled: false,
        warning: false,
        reasonContains: 'Bloqueada',
      );
    });

    test(
      'WebM advierte en Web si el navegador no reporta capacidades WebM',
      () {
        final profile = webProfile(
          HardwareCapabilityLevel.high,
          mediaCapabilities: const <String>[
            'MediaRecorder: video/mp4;codecs=avc1.42E01E,mp4a.40.2',
          ],
        );
        final matrix = builder.build(profile);
        expectDecision(
          matrix,
          matrix.containerById(OutputCatalog.idWebm),
          enabled: true,
          warning: true,
          reasonContains: 'WebM',
        );
      },
    );
  });
}
