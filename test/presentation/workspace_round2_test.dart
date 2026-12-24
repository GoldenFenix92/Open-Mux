import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/media_orientation.dart';
import 'package:open_mux/features/media/domain/entities/output_catalog.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/media/domain/errors/engine_exception.dart';
import 'package:open_mux/features/settings/domain/entities/app_settings.dart';
import 'package:open_mux/features/settings/domain/entities/dependency_install.dart';
import 'package:open_mux/features/workspace/domain/entities/workspace_flow.dart';
import 'package:open_mux/features/workspace/presentation/state/workspace_controller.dart';

import '../helpers/test_doubles.dart';

MediaMetadata verticalMetadata() {
  return const MediaMetadata(
    title: 'Video vertical',
    author: 'Autora',
    duration: Duration(seconds: 60),
    originalWidth: 1080,
    originalHeight: 1920,
    originalFps: 60,
    audioTrackCount: 2,
    availableFormats: <MediaFormatOption>[
      MediaFormatOption(
        id: 'v1080',
        label: '1080p',
        extension: 'mp4',
        width: 1080,
        height: 1920,
        fps: 60,
      ),
      MediaFormatOption(
        id: 'a1',
        label: 'Audio',
        extension: 'm4a',
        isAudioOnly: true,
        bitrateKbps: 128,
      ),
    ],
  );
}

void main() {
  group('Preset inteligente y orientación al inspeccionar', () {
    test(
      'aplica preset recomendado, detecta orientación vertical y la usa por defecto',
      () async {
        final backend = FakeMediaBackend(metadata: verticalMetadata());
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        await controller.inspectUrl('https://example.com/vertical');

        expect(controller.flowStage, WorkspaceFlowStage.presetReady);
        expect(controller.detectedOrientation, DetectedOrientation.portrait);
        expect(controller.outputOrientation, OutputOrientation.original);
        expect(
          controller.orientationEffect,
          contains('Sin recorte ni relleno'),
        );
        expect(controller.presetSummary, isNotNull);
        expect(controller.presetSummary, contains('1080p'));
        expect(controller.recommendedIds, contains(OutputCatalog.id1080p));
        expect(controller.presetNotes.join(' '), contains('Vertical'));
        expect(controller.selectedContainer?.option.id, OutputCatalog.idMp4);
        expect(controller.selectedCodec?.option.id, OutputCatalog.idH264);
        expect(controller.selectedResolution?.option.id, OutputCatalog.id1080p);
        expect(controller.selectedFrameRate?.option.id, OutputCatalog.id60fps);
        expect(controller.selectedAudioFormat?.option.id, OutputCatalog.idMp3);
        expect(
          controller.selectedAudioBitrate?.option.id,
          OutputCatalog.id192kbps,
        );
        expect(controller.requiresWarningConfirmation, isFalse);
        expect(controller.startBlockedReason, isNull);

        expect(controller.startProcessing(), isTrue);
        final request = backend.requests.single;
        final export = request.export as VideoExportConfiguration;
        expect(export.orientation, OutputOrientation.original);
        expect(export.sourceWidth, 1080);
        expect(export.sourceHeight, 1920);
        expect(export.appliesPadding, isFalse);
        expect(controller.flowStage, WorkspaceFlowStage.queued);
      },
    );

    test(
      'cambiar orientación manualmente refleja relleno (pad) y se respeta al procesar',
      () async {
        final backend = FakeMediaBackend(metadata: verticalMetadata());
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/vertical');

        controller.selectOrientation(OutputOrientation.landscape);
        expect(controller.outputOrientation, OutputOrientation.landscape);
        expect(controller.orientationEffect, contains('relleno (pad)'));
        expect(controller.selectedOrientationIsManual, isTrue);

        controller.selectResolution(OutputCatalog.id720p);
        expect(controller.selectedResolution?.option.id, OutputCatalog.id720p);

        expect(controller.startProcessing(), isTrue);
        final export =
            backend.requests.single.export as VideoExportConfiguration;
        expect(export.orientation, OutputOrientation.landscape);
        expect(export.resolution.id, OutputCatalog.id720p);
        expect(export.appliesPadding, isTrue);
        expect(export.summary, contains('relleno (pad)'));
      },
    );

    test(
      'en Web el preset evita advertencias y una opción exigente exige confirmación',
      () async {
        final backend = FakeMediaBackend(
          metadata: const MediaMetadata(
            title: 'Web 1080p',
            originalWidth: 1920,
            originalHeight: 1080,
            originalFps: 60,
            availableFormats: <MediaFormatOption>[
              MediaFormatOption(
                id: 'v1080',
                label: '1080p',
                extension: 'mp4',
                width: 1920,
                height: 1080,
                fps: 60,
              ),
            ],
          ),
        );
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            webProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');

        expect(controller.selectedResolution?.option.id, OutputCatalog.id720p);
        expect(controller.selectedFrameRate?.option.id, OutputCatalog.id30fps);
        expect(controller.activeWarnings, isEmpty);
        expect(controller.canStartProcessing, isTrue);

        controller.selectResolution(OutputCatalog.id1080p);
        expect(controller.requiresWarningConfirmation, isTrue);
        expect(controller.canStartProcessing, isFalse);
        expect(controller.startBlockedReason, contains('alerta de calidad'));
        expect(controller.startProcessing(), isFalse);
        expect(backend.requests, isEmpty);
      },
    );
  });

  group('Portapapeles al abrir, banner y pegado contextual', () {
    test(
      'initialize detecta una URL válida sin bloquear y permite colocarla',
      () async {
        final clipboard = FakeClipboardGateway(
          text: '  https://example.com/compartido  ',
        );
        final backend = FakeMediaBackend();
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
          clipboardGateway: clipboard,
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        await pumpEventQueue();

        expect(
          controller.clipboardSuggestion,
          'https://example.com/compartido',
        );
        expect(clipboard.readCalls, greaterThan(0));

        await controller.useClipboardSuggestion();
        expect(controller.urlDraft, 'https://example.com/compartido');
        expect(controller.clipboardSuggestion, isNull);
        expect(controller.metadata, isNotNull);

        // La URL ya procesada en la sesión no vuelve a sugerirse.
        await controller.checkClipboard();
        expect(controller.clipboardSuggestion, isNull);
      },
    );

    test(
      'ignora la URL actual, las descartadas y los errores de lectura',
      () async {
        final clipboard = FakeClipboardGateway(
          text: 'https://example.com/actual',
        );
        final backend = FakeMediaBackend();
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
          clipboardGateway: clipboard,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        controller.updateUrlDraft('https://example.com/actual');
        await controller.checkClipboard();
        expect(controller.clipboardSuggestion, isNull);

        clipboard.text = 'https://example.com/otra';
        await controller.checkClipboard();
        expect(controller.clipboardSuggestion, 'https://example.com/otra');
        controller.dismissClipboardSuggestion();
        expect(controller.clipboardSuggestion, isNull);
        await controller.checkClipboard();
        expect(controller.clipboardSuggestion, isNull);

        clipboard.throwOnRead = true;
        await controller.checkClipboard();
        expect(controller.clipboardSuggestion, isNull);
      },
    );

    test(
      'pegar último enlace devuelve la URL del portapapeles o avisa si no hay',
      () async {
        final clipboard = FakeClipboardGateway(
          text: 'https://example.com/pegado',
        );
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: FakeMediaBackend(),
          clipboardGateway: clipboard,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        final pasted = await controller.pasteLastClipboardLink();
        expect(pasted, 'https://example.com/pegado');
        expect(controller.urlDraft, 'https://example.com/pegado');

        // Si el portapapeles ya no contiene un enlace, se reutiliza el último
        // enlace válido recordado en la sesión.
        clipboard.text = 'sin enlace aquí';
        final remembered = await controller.pasteLastClipboardLink();
        expect(remembered, 'https://example.com/pegado');

        final emptyController = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: FakeMediaBackend(),
          clipboardGateway: FakeClipboardGateway(text: 'texto sin enlace'),
        );
        addTearDown(emptyController.dispose);
        final none = await emptyController.pasteLastClipboardLink();
        expect(none, isNull);
        expect(emptyController.actionError, contains('No hay ningún enlace'));
      },
    );

    test(
      'initialize no falla si el portapapeles lanza una excepción',
      () async {
        final clipboard = FakeClipboardGateway()..throwOnRead = true;
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: FakeMediaBackend(),
          clipboardGateway: clipboard,
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        await pumpEventQueue();
        expect(controller.isHardwareInitialized, isTrue);
        expect(controller.clipboardSuggestion, isNull);
      },
    );
  });

  group('Fallback de motor remoto y descarga bajo demanda', () {
    test(
      'escritorio: fallo de motor remoto/local ofrece instalar y reintenta la inspección',
      () async {
        final installer = FakeDependencyInstaller();
        var builderCalls = 0;
        final healthyBackend = FakeMediaBackend();
        final failingBackend = FakeMediaBackend(
          inspectError: const BackendException(
            'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda.',
          ),
        );
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          engineBuilder: (_) {
            builderCalls++;
            return builderCalls == 1 ? failingBackend : healthyBackend;
          },
          settings: const AppSettings(
            workerBaseUrl: 'https://worker.example.com',
          ),
          dependencyInstaller: installer,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        expect(controller.canInstallDependencies, isTrue);

        await controller.inspectUrl('https://example.com/video');

        expect(controller.metadata, isNull);
        expect(controller.inspectionError, contains('yt-dlp'));
        expect(controller.flowStage, WorkspaceFlowStage.engineFallback);
        expect(controller.engineFallbackMessage, contains('yt-dlp'));
        expect(controller.fallbackGuidance, isNotEmpty);
        expect(controller.isInstallingDependencies, isFalse);

        final installed = await controller.installLocalDependencies();

        expect(installed, isTrue);
        expect(installer.installCalls, 1);
        expect(installer.requests.single, <String>['yt-dlp', 'ffmpeg']);
        expect(builderCalls, 2);
        expect(controller.isInstallingDependencies, isFalse);
        expect(
          controller.installProgress?.phase,
          DependencyInstallPhase.completed,
        );
        expect(controller.installError, isNull);
        expect(controller.actionError, isNull);
        expect(controller.engineFallbackMessage, isNull);
        expect(controller.fallbackGuidance, isEmpty);
        // Reintento automático de la inspección con el motor ya reconstruido.
        expect(controller.metadata?.title, 'Contenido de prueba');
        expect(controller.flowStage, WorkspaceFlowStage.presetReady);
        expect(controller.engineFallbackMessage, isNull);
      },
    );

    test('si la descarga falla mantiene el aviso y expone el error', () async {
      final installer = FakeDependencyInstaller(
        failOnInstall: true,
        failureMessage: 'La verificación SHA-256 falló.',
      );
      final controller = WorkspaceController(
        hardwareService: FixedHardwareService(
          ioProfile(HardwareCapabilityLevel.high),
        ),
        backend: FakeMediaBackend(
          inspectError: const BackendException(
            'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda.',
          ),
        ),
        dependencyInstaller: installer,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');

      final result = await controller.installLocalDependencies();
      expect(result, isFalse);
      expect(controller.installError, 'La verificación SHA-256 falló.');
      expect(controller.isInstallingDependencies, isFalse);
      expect(controller.engineFallbackMessage, isNotNull);
      expect(controller.actionError, 'La verificación SHA-256 falló.');
    });

    test('Web: nunca instala binarios y muestra alternativas claras', () async {
      final installer = FakeDependencyInstaller();
      final controller = WorkspaceController(
        hardwareService: FixedHardwareService(
          webProfile(HardwareCapabilityLevel.high),
        ),
        backend: FakeMediaBackend(
          inspectError: const BackendException('El worker no responde.'),
        ),
        dependencyInstaller: installer,
        isWeb: true,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      expect(controller.canInstallDependencies, isFalse);

      await controller.inspectUrl('https://example.com/video');

      expect(controller.inspectionError, 'El worker no responde.');
      expect(controller.flowStage, WorkspaceFlowStage.engineFallback);
      expect(
        controller.engineFallbackMessage,
        contains('No es posible instalar binarios'),
      );
      expect(
        controller.fallbackGuidance.join(' '),
        contains('cliente de escritorio'),
      );
      expect(controller.fallbackGuidance.join(' '), contains('Ajustes'));

      final result = await controller.installLocalDependencies();
      expect(result, isFalse);
      expect(installer.installCalls, 0);
      expect(
        controller.installError,
        contains('solo está disponible en la app de escritorio'),
      );
    });

    test(
      'un fallo de tarea por dependencia local ausente activa el fallback',
      () async {
        final backend = FakeMediaBackend();
        final installer = FakeDependencyInstaller();
        final controller = WorkspaceController(
          hardwareService: FixedHardwareService(
            ioProfile(HardwareCapabilityLevel.high),
          ),
          backend: backend,
          dependencyInstaller: installer,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');
        expect(controller.startProcessing(), isTrue);

        backend.controllers.single.add(
          const ProcessingFailed(
            message:
                'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda.',
            code: 'ytdlp_missing',
          ),
        );
        await pumpEventQueue();

        expect(controller.tasks.single.status, ProcessingTaskStatus.failed);
        expect(controller.flowStage, WorkspaceFlowStage.engineFallback);
        expect(controller.engineFallbackMessage, contains('yt-dlp'));
        expect(controller.canInstallDependencies, isTrue);
      },
    );
  });
}
