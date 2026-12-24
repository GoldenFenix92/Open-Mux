import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/output_catalog.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';
import 'package:open_mux/features/media/domain/errors/engine_exception.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/workspace/presentation/state/workspace_controller.dart';

import '../helpers/test_doubles.dart';

void main() {
  WorkspaceController buildController({
    required HardwareProfile profile,
    required FakeMediaBackend backend,
    bool isWeb = false,
  }) {
    return WorkspaceController(
      hardwareService: FixedHardwareService(profile),
      backend: backend,
      isWeb: isWeb,
    );
  }

  group('Inicialización y hardware', () {
    test(
      'initialize carga perfil, matriz y valores por defecto seguros (Web)',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.high),
          backend: backend,
          isWeb: true,
        );
        addTearDown(controller.dispose);

        expect(controller.isHardwareInitialized, isFalse);
        expect(controller.qualityMatrix, isNull);
        expect(controller.startBlockedReason, contains('diagnóstico'));

        await controller.initialize();

        expect(controller.isHardwareInitialized, isTrue);
        expect(controller.isLoadingHardware, isFalse);
        expect(controller.hardwareError, isNull);
        expect(controller.hardwareProfile, isNotNull);
        expect(controller.qualityMatrix, isNotNull);
        expect(controller.isWeb, isTrue);

        // Defaults seguros: MP4, 720p (1080p advierte en Web), 30 fps, 192 kbps.
        expect(controller.exportKind, ExportKind.video);
        expect(controller.selectedContainer?.option.id, OutputCatalog.idMp4);
        expect(controller.selectedResolution?.option.id, OutputCatalog.id720p);
        expect(controller.selectedFrameRate?.option.id, OutputCatalog.id30fps);
        expect(
          controller.selectedMp3Bitrate?.option.id,
          OutputCatalog.id192kbps,
        );
        expect(controller.activeWarnings, isEmpty);
        expect(controller.requiresWarningConfirmation, isFalse);
      },
    );

    test(
      'perfil IO extremo elige 1080p como valor seguro por defecto',
      () async {
        final controller = buildController(
          profile: ioProfile(HardwareCapabilityLevel.extreme),
          backend: FakeMediaBackend(),
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        expect(controller.selectedResolution?.option.id, OutputCatalog.id1080p);
        expect(controller.selectedFrameRate?.option.id, OutputCatalog.id30fps);
        expect(
          controller.selectedMp3Bitrate?.option.id,
          OutputCatalog.id192kbps,
        );
      },
    );

    test('perfil IO bajo evita opciones con advertencia por defecto', () async {
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.low),
        backend: FakeMediaBackend(),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.selectedResolution?.option.id, OutputCatalog.id480p);
      expect(controller.selectedFrameRate?.option.id, OutputCatalog.id30fps);
      expect(controller.selectedMp3Bitrate?.option.id, OutputCatalog.id192kbps);
      expect(controller.activeWarnings, isEmpty);
    });

    test(
      'initialize es idempotente y refreshHardware vuelve a analizar',
      () async {
        final service = FixedHardwareService(
          ioProfile(HardwareCapabilityLevel.medium),
        );
        final controller = WorkspaceController(
          hardwareService: service,
          backend: FakeMediaBackend(),
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        await controller.initialize();
        expect(service.analyzeCalls, 1);

        await controller.refreshHardware();
        expect(service.analyzeCalls, 2);
        expect(controller.isHardwareInitialized, isTrue);
      },
    );

    test('propaga errores del servicio de hardware de forma legible', () async {
      final service = FixedHardwareService(
        ioProfile(HardwareCapabilityLevel.low),
      )..error = BackendException('No se pudo leer la memoria del sistema');
      final controller = WorkspaceController(
        hardwareService: service,
        backend: FakeMediaBackend(),
      );
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(
        controller.hardwareError,
        'No se pudo leer la memoria del sistema',
      );
      expect(controller.hardwareProfile, isNull);
      expect(controller.qualityMatrix, isNull);
      expect(controller.isLoadingHardware, isFalse);
      expect(controller.startBlockedReason, isNotNull);
    });
  });

  group('URL y metadatos', () {
    test(
      'rechaza URLs vacías o con esquema no permitido sin llamar al backend',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: ioProfile(HardwareCapabilityLevel.high),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        await controller.inspectUrl('   ');
        expect(controller.inspectionError, contains('Ingresa un enlace'));
        expect(controller.metadata, isNull);
        expect(controller.isInspecting, isFalse);

        await controller.inspectUrl('ftp://example.com/archivo');
        expect(controller.inspectionError, contains('http'));
        expect(controller.metadata, isNull);
        expect(backend.requests, isEmpty);
      },
    );

    test('inspecciona una URL válida y habilita el inicio', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.canStartProcessing, isFalse);
      await controller.inspectUrl('  https://example.com/video  ');

      expect(controller.inspectionError, isNull);
      expect(controller.isInspecting, isFalse);
      expect(controller.metadata?.title, 'Contenido de prueba');
      expect(controller.canStartProcessing, isTrue);
      expect(controller.startBlockedReason, isNull);
    });

    test('muestra errores legibles del backend al inspeccionar', () async {
      final backend = FakeMediaBackend(
        inspectError: BackendException('El contenido es privado.'),
      );
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      await controller.inspectUrl('https://example.com/video');
      expect(controller.inspectionError, 'El contenido es privado.');
      expect(controller.metadata, isNull);
      expect(controller.isInspecting, isFalse);
      expect(controller.startBlockedReason, contains('Inspecciona'));
    });

    test(
      'ignora respuestas obsoletas si la URL cambia durante la inspección',
      () async {
        final backend = FakeMediaBackend();
        final completer = Completer<MediaMetadata>();
        backend.inspectCompleter = completer;
        final controller = buildController(
          profile: ioProfile(HardwareCapabilityLevel.high),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        final pending = controller.inspectUrl('https://example.com/primera');
        expect(controller.isInspecting, isTrue);

        controller.updateUrlDraft('https://example.com/segunda');
        expect(controller.isInspecting, isFalse);

        completer.complete(const MediaMetadata(title: 'Respuesta obsoleta'));
        await pending;

        expect(controller.metadata, isNull);
        expect(controller.inspectionError, isNull);
        expect(controller.canStartProcessing, isFalse);
      },
    );

    test('clearInspection limpia metadatos, error y borrador', () async {
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: FakeMediaBackend(),
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');
      expect(controller.metadata, isNotNull);

      controller.updateUrlDraft('https://example.com/otra');
      controller.clearInspection();
      expect(controller.metadata, isNull);
      expect(controller.inspectionError, isNull);
      expect(controller.urlDraft, 'https://example.com/otra');
    });
  });

  group('Selección, advertencias Web y confirmación', () {
    test(
      'seleccionar 1080p en Web activa la advertencia y bloquea el inicio',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.high),
          backend: backend,
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');

        expect(controller.canStartProcessing, isTrue);
        controller.selectResolution(OutputCatalog.id1080p);

        expect(controller.activeWarnings, hasLength(1));
        expect(
          controller.activeWarnings.single.optionId,
          OutputCatalog.id1080p,
        );
        expect(controller.activeWarnings.single.title, contains('1080p'));
        expect(controller.activeWarnings.single.reason, contains('navegador'));
        expect(controller.requiresWarningConfirmation, isTrue);
        expect(controller.canStartProcessing, isFalse);
        expect(controller.startBlockedReason, contains('alerta de calidad'));

        expect(controller.startProcessing(), isFalse);
        expect(controller.tasks, isEmpty);
        expect(controller.actionError, contains('alerta de calidad'));
        expect(backend.requests, isEmpty);
      },
    );

    test(
      'la confirmación habilita el inicio y se reinicia al cambiar la selección',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.high),
          backend: backend,
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');

        controller.selectResolution(OutputCatalog.id1080p);
        controller.setWarningAcknowledged(true);
        expect(controller.warningAcknowledged, isTrue);
        expect(controller.requiresWarningConfirmation, isFalse);
        expect(controller.canStartProcessing, isTrue);

        controller.setWarningAcknowledged(false);
        expect(controller.requiresWarningConfirmation, isTrue);
        expect(controller.canStartProcessing, isFalse);

        controller.setWarningAcknowledged(true);
        controller.selectFrameRate(OutputCatalog.id60fps);
        expect(controller.warningAcknowledged, isFalse);
        expect(controller.activeWarnings, hasLength(2));
        expect(controller.canStartProcessing, isFalse);

        // Volver a una opción sin advertencia limpia la alerta.
        controller.selectFrameRate(OutputCatalog.id30fps);
        controller.selectResolution(OutputCatalog.id720p);
        expect(controller.activeWarnings, isEmpty);
        expect(controller.requiresWarningConfirmation, isFalse);
      },
    );

    test(
      'no se pueden seleccionar opciones bloqueadas o inexistentes',
      () async {
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.medium),
          backend: FakeMediaBackend(),
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        final initialResolution = controller.selectedResolution?.option.id;
        controller.selectResolution(OutputCatalog.id4320p);
        expect(controller.selectedResolution?.option.id, initialResolution);

        controller.selectFrameRate(OutputCatalog.id120fps);
        expect(controller.selectedFrameRate?.option.id, OutputCatalog.id30fps);

        controller.selectVideoContainer('inexistente');
        expect(controller.selectedContainer?.option.id, OutputCatalog.idMp4);

        controller.selectMp3Bitrate(OutputCatalog.id256kbps);
        expect(
          controller.selectedMp3Bitrate?.option.id,
          OutputCatalog.id256kbps,
        );
      },
    );

    test(
      'cambiar a MP3 usa solo la advertencia del bitrate seleccionado',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.high),
          backend: backend,
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');

        controller.selectResolution(OutputCatalog.id1080p);
        controller.setWarningAcknowledged(true);

        controller.selectExportKind(ExportKind.audioMp3);
        expect(controller.warningAcknowledged, isFalse);
        expect(controller.activeWarnings, isEmpty);
        expect(controller.canStartProcessing, isTrue);

        controller.selectMp3Bitrate(OutputCatalog.id320kbps);
        expect(controller.activeWarnings, hasLength(1));
        expect(
          controller.activeWarnings.single.optionId,
          OutputCatalog.id320kbps,
        );
        expect(controller.warningAcknowledged, isFalse);

        controller.selectMp3Bitrate(OutputCatalog.id256kbps);
        expect(controller.activeWarnings, isEmpty);
        expect(controller.canStartProcessing, isTrue);
      },
    );

    test(
      'aceptar la confirmación sin advertencias activas no tiene efecto',
      () async {
        final controller = buildController(
          profile: webProfile(HardwareCapabilityLevel.high),
          backend: FakeMediaBackend(),
          isWeb: true,
        );
        addTearDown(controller.dispose);
        await controller.initialize();

        controller.setWarningAcknowledged(true);
        expect(controller.warningAcknowledged, isFalse);
      },
    );
  });

  group('Inicio y seguimiento de tareas', () {
    test('inicia una tarea de video con la configuración elegida', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');

      controller.selectResolution(OutputCatalog.id2160p);
      controller.setWarningAcknowledged(true);
      expect(controller.startProcessing(), isTrue);

      expect(backend.requests, hasLength(1));
      final request = backend.requests.single;
      expect(request.sourceUrl, 'https://example.com/video');
      expect(request.title, 'Contenido de prueba');
      expect(request.export, isA<VideoExportConfiguration>());
      final video = request.export as VideoExportConfiguration;
      expect(video.container, VideoContainer.mp4);
      expect(video.resolution.id, OutputCatalog.id2160p);
      expect(video.frameRate.id, OutputCatalog.id30fps);

      expect(controller.tasks, hasLength(1));
      final task = controller.tasks.single;
      expect(task.id, request.taskId);
      expect(task.status, ProcessingTaskStatus.analyzing);
      expect(task.engineName, 'Worker de prueba');
      expect(task.progress, greaterThan(0));
      expect(controller.activeTaskCount, 1);

      // Tras iniciar con advertencia se exige confirmar de nuevo.
      expect(controller.warningAcknowledged, isFalse);
      expect(controller.canStartProcessing, isFalse);
    });

    test(
      'inicia una tarea MP3 con bitrate seleccionado y completa el ciclo',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: ioProfile(HardwareCapabilityLevel.high),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');

        controller.selectExportKind(ExportKind.audioMp3);
        controller.selectMp3Bitrate(OutputCatalog.id320kbps);
        expect(controller.startProcessing(), isTrue);

        final request = backend.requests.single;
        expect(request.export, isA<Mp3ExportConfiguration>());
        expect((request.export as Mp3ExportConfiguration).bitrateKbps, 320);
        expect(
          request.toJson()['output_filename'],
          'contenido_de_prueba_320kbps.mp3',
        );

        final stream = backend.controllers.single;
        stream.add(
          const ProcessingProgress(
            status: ProcessingTaskStatus.processing,
            progress: 0.5,
            message: 'Convirtiendo a MP3…',
          ),
        );
        await pumpEventQueue();
        expect(controller.tasks.single.status, ProcessingTaskStatus.processing);
        expect(controller.tasks.single.progressPercent, 50);
        expect(controller.tasks.single.statusMessage, 'Convirtiendo a MP3…');

        stream.add(
          const ProcessingCompleted(
            outputLocation: 'https://cdn.example.com/out.mp3',
          ),
        );
        await pumpEventQueue();
        final done = controller.tasks.single;
        expect(done.status, ProcessingTaskStatus.completed);
        expect(done.progress, 1);
        expect(done.progressPercent, 100);
        expect(done.outputLocation, 'https://cdn.example.com/out.mp3');
        expect(controller.activeTaskCount, 0);

        // Eventos tardíos se ignoran en estados terminales.
        stream.add(const ProcessingFailed(message: 'Tarde'));
        await pumpEventQueue();
        expect(controller.tasks.single.status, ProcessingTaskStatus.completed);
      },
    );

    test('registra errores legibles cuando el backend falla', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');
      expect(controller.startProcessing(), isTrue);

      backend.controllers.single.add(
        const ProcessingFailed(
          message: 'El archivo de origen ya no está disponible.',
          code: 'source_gone',
        ),
      );
      await pumpEventQueue();

      final task = controller.tasks.single;
      expect(task.status, ProcessingTaskStatus.failed);
      expect(task.errorMessage, 'El archivo de origen ya no está disponible.');
      expect(task.statusMessage, 'La tarea falló.');
    });

    test('un error del stream marca la tarea como fallida', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');
      controller.startProcessing();

      backend.controllers.single.addError(
        BackendException('Conexión perdida con el worker.'),
      );
      await pumpEventQueue();

      final task = controller.tasks.single;
      expect(task.status, ProcessingTaskStatus.failed);
      expect(task.errorMessage, 'Conexión perdida con el worker.');
    });

    test('si el stream termina sin completar, la tarea falla', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');
      controller.startProcessing();

      await backend.controllers.single.close();
      await pumpEventQueue();

      final task = controller.tasks.single;
      expect(task.status, ProcessingTaskStatus.failed);
      expect(task.errorMessage, contains('sin completar'));
    });

    test(
      'cancelar una tarea activa la marca como cancelada y avisa al backend',
      () async {
        final backend = FakeMediaBackend();
        final controller = buildController(
          profile: ioProfile(HardwareCapabilityLevel.high),
          backend: backend,
        );
        addTearDown(controller.dispose);
        await controller.initialize();
        await controller.inspectUrl('https://example.com/video');
        controller.startProcessing();
        final taskId = controller.tasks.single.id;

        await controller.cancelTask(taskId);

        expect(controller.tasks.single.status, ProcessingTaskStatus.cancelled);
        expect(controller.tasks.single.statusMessage, contains('usuario'));
        expect(backend.cancelledTaskIds, <String>[taskId]);

        // Cancelar una tarea terminal no hace nada.
        await controller.cancelTask(taskId);
        expect(backend.cancelledTaskIds, hasLength(1));
      },
    );

    test('quitar y limpiar tareas terminales conserva las activas', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');

      controller.startProcessing();
      final firstId = controller.tasks.single.id;
      await controller.cancelTask(firstId);
      expect(controller.hasFinishedTasks, isTrue);

      controller.startProcessing();
      final secondId = controller.tasks.first.id;
      expect(controller.tasks, hasLength(2));

      // La tarea activa no se puede quitar individualmente.
      controller.removeTask(secondId);
      expect(controller.tasks, hasLength(2));

      await controller.cancelTask(secondId);
      controller.removeTask(secondId);
      expect(controller.tasks.map((task) => task.id), <String>[firstId]);

      controller.startProcessing();
      controller.clearFinishedTasks();
      expect(controller.tasks, hasLength(1));
      expect(controller.tasks.single.status, ProcessingTaskStatus.analyzing);
      expect(controller.tasks.first.status, ProcessingTaskStatus.analyzing);
    });

    test('no inicia sin metadatos y expone el motivo', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.startProcessing(), isFalse);
      expect(controller.tasks, isEmpty);
      expect(controller.actionError, contains('Inspecciona'));
    });

    test('dispose cancela suscripciones y libera el backend', () async {
      final backend = FakeMediaBackend();
      final controller = buildController(
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      await controller.initialize();
      await controller.inspectUrl('https://example.com/video');
      controller.startProcessing();

      controller.dispose();
      await pumpEventQueue();
      expect(backend.disposed, isTrue);
    });
  });
}
