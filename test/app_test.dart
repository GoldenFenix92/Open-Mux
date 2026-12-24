import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/app.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';
import 'package:open_mux/features/media/domain/errors/engine_exception.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/settings/data/dependency_service_stub.dart';
import 'package:open_mux/features/settings/data/repositories/shared_preferences_settings_repository.dart';
import 'package:open_mux/features/settings/domain/entities/app_settings.dart';
import 'package:open_mux/features/settings/presentation/state/settings_controller.dart';
import 'package:open_mux/features/workspace/presentation/state/workspace_controller.dart';
import 'package:open_mux/features/media/presentation/widgets/render_quality_alert.dart';
import 'package:open_mux/features/media/presentation/widgets/web_render_quality_alert.dart';

import './helpers/test_doubles.dart';

/// Monta la aplicación completa con hardware/backend controlados.
Future<WorkspaceController> pumpOpenMux(
  WidgetTester tester, {
  required HardwareProfile profile,
  required FakeMediaBackend backend,
  bool isWeb = false,
  Size size = const Size(1440, 1100),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller = WorkspaceController(
    hardwareService: FixedHardwareService(profile),
    backend: backend,
    isWeb: isWeb,
  );
  addTearDown(controller.dispose);

  await controller.initialize();
  final settingsController = SettingsController(
    repository: InMemorySettingsRepository(),
    dependencyService: const UnavailableDependencyService(),
    defaults: const AppSettings(),
    initialSettings: const AppSettings(),
    onSettingsChanged: controller.applySettings,
  );
  addTearDown(settingsController.dispose);
  await tester.pumpWidget(
    OpenMuxApp(controller: controller, settingsController: settingsController),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> enterAndInspect(WidgetTester tester, String url) async {
  final field = find.byType(TextField).first;
  await tester.ensureVisible(field);
  await tester.enterText(field, url);
  await tester.pump();
  final button = find.text('Inspeccionar');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

FilledButton startButton(WidgetTester tester) {
  return tester.widget<FilledButton>(
    find.byKey(const ValueKey('start-task-button')),
  );
}

void main() {
  testWidgets(
    'móvil: navegación inferior y cambio entre Trabajo, Hardware y Acerca de',
    (tester) async {
      await pumpOpenMux(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: FakeMediaBackend(),
        size: const Size(390, 844),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Open Mux'), findsOneWidget);
      expect(find.text('Multimedia open source'), findsNothing);
      expect(find.text('Descarga, convierte y renderiza'), findsOneWidget);
      expect(find.textContaining('Uso responsable'), findsOneWidget);

      await tester.tap(find.text('Hardware'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Hardware y capacidades'), findsOneWidget);
      expect(find.text('Matriz de calidades de salida'), findsOneWidget);
      expect(find.text('Diagnóstico de hardware detectado'), findsOneWidget);

      await tester.tap(find.text('Acerca de'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Licencia MIT'), findsOneWidget);
      expect(find.text('Backend de procesamiento'), findsOneWidget);
      expect(
        find.textContaining('Sin anuncios, sin rastreadores'),
        findsOneWidget,
      );

      await tester.tap(find.text('Trabajo'));
      await tester.pumpAndSettle();
      expect(find.text('Descarga, convierte y renderiza'), findsOneWidget);
    },
  );

  testWidgets(
    'escritorio: barra lateral, inspección, inicio y progreso de tarea',
    (tester) async {
      final backend = FakeMediaBackend();
      await pumpOpenMux(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Multimedia open source'), findsOneWidget);
      expect(find.textContaining('Worker de prueba'), findsWidgets);
      expect(find.text('Tareas'), findsOneWidget);
      expect(find.textContaining('Aún no hay trabajos'), findsOneWidget);

      // El botón de inicio está deshabilitado hasta inspeccionar un enlace.
      expect(startButton(tester).onPressed, isNull);
      expect(
        find.textContaining('Inspecciona un enlace válido'),
        findsOneWidget,
      );

      await enterAndInspect(tester, 'https://example.com/video');
      expect(find.text('Contenido de prueba'), findsOneWidget);
      expect(find.text('Autor de prueba'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);
      expect(backend.requests, isEmpty);
      expect(startButton(tester).onPressed, isNotNull);

      final start = find.byKey(const ValueKey('start-task-button'));
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('download-filename-field')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('download-confirm-button')));
      await tester.pumpAndSettle();

      expect(backend.requests, hasLength(1));
      final request = backend.requests.single;
      expect(request.sourceUrl, 'https://example.com/video');
      expect(request.export, isA<VideoExportConfiguration>());
      final video = request.export as VideoExportConfiguration;
      expect(video.container, VideoContainer.mp4);
      // El preset inteligente limita la salida a la resolución del origen (720p).
      expect(video.resolution.id, '720p');
      expect(video.frameRate.id, '30fps');
      expect(find.text('Analizando'), findsOneWidget);

      final stream = backend.controllers.single;
      stream.add(
        const ProcessingProgress(
          status: ProcessingTaskStatus.processing,
          progress: 0.5,
          message: 'Codificando video…',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Codificando video…'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Procesando'), findsOneWidget);

      stream.add(
        const ProcessingCompleted(
          outputLocation: 'https://cdn.example.com/resultado.mp4',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Completada'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(
        find.text('https://cdn.example.com/resultado.mp4'),
        findsOneWidget,
      );
      expect(find.text('Resultado'), findsOneWidget);
    },
  );

  testWidgets(
    'Web: alerta de renderizado, confirmación obligatoria y reinicio tras iniciar',
    (tester) async {
      final backend = FakeMediaBackend();
      final controller = await pumpOpenMux(
        tester,
        profile: webProfile(HardwareCapabilityLevel.high),
        backend: backend,
        isWeb: true,
      );
      controller.setAdvancedMode(true);
      await tester.pumpAndSettle();

      expect(find.text('Perfil web conservador'), findsNothing);
      expect(find.textContaining('Perfil web conservador'), findsOneWidget);
      expect(find.byType(WebRenderQualityAlert), findsNothing);
      expect(find.byType(RenderQualityAlert), findsNothing);

      await enterAndInspect(tester, 'https://example.com/video');
      expect(startButton(tester).onPressed, isNotNull);

      final chip1080 = find.text('1080p');
      await tester.ensureVisible(chip1080);
      await tester.pumpAndSettle();
      await tester.tap(chip1080);
      await tester.pumpAndSettle();

      expect(find.byType(WebRenderQualityAlert), findsOneWidget);
      expect(find.byType(RenderQualityAlert), findsOneWidget);
      expect(
        find.text('Alerta de calidad de renderizado en Web'),
        findsOneWidget,
      );
      expect(find.textContaining('Reduce la resolución'), findsOneWidget);
      expect(
        find.textContaining('worker de procesamiento dedicado'),
        findsOneWidget,
      );
      expect(find.text('Resolución: 1080p'), findsOneWidget);
      expect(controller.requiresWarningConfirmation, isTrue);
      expect(startButton(tester).onPressed, isNull);

      // Intentar iniciar sin confirmar no crea tareas.
      final start = find.byKey(const ValueKey('start-task-button'));
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      expect(startButton(tester).onPressed, isNull);
      expect(backend.requests, isEmpty);

      final checkbox = find.byKey(const ValueKey('render-quality-ack'));
      await tester.ensureVisible(checkbox);
      await tester.pumpAndSettle();
      await tester.tap(checkbox);
      await tester.pumpAndSettle();
      expect(controller.warningAcknowledged, isTrue);
      expect(startButton(tester).onPressed, isNotNull);

      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();

      // Antes de descargar se pide confirmar nombre/ubicación.
      expect(
        find.byKey(const ValueKey('download-filename-field')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('download-confirm-button')));
      await tester.pumpAndSettle();

      expect(backend.requests, hasLength(1));
      final video = backend.requests.single.export as VideoExportConfiguration;
      expect(video.resolution.id, '1080p');
      expect(controller.tasks, hasLength(1));
      expect(controller.warningAcknowledged, isFalse);
      expect(startButton(tester).onPressed, isNull);
      // La alerta sigue visible porque la selección exigente sigue activa.
      expect(find.byType(WebRenderQualityAlert), findsOneWidget);
    },
  );

  testWidgets('escritorio: alerta reutilizable no-Web para 4K y confirmación', (
    tester,
  ) async {
    final backend = FakeMediaBackend();
    final controller = await pumpOpenMux(
      tester,
      profile: ioProfile(HardwareCapabilityLevel.high),
      backend: backend,
    );
    controller.setAdvancedMode(true);
    await tester.pumpAndSettle();
    await enterAndInspect(tester, 'https://example.com/video');

    final chip4k = find.text('2160p (4K)');
    await tester.ensureVisible(chip4k);
    await tester.pumpAndSettle();
    await tester.tap(chip4k);
    await tester.pumpAndSettle();

    expect(find.byType(WebRenderQualityAlert), findsNothing);
    expect(find.byType(RenderQualityAlert), findsOneWidget);
    expect(find.text('Advertencia de calidad de renderizado'), findsOneWidget);
    expect(find.text('Alerta de calidad de renderizado en Web'), findsNothing);
    expect(find.text('Resolución: 2160p (4K)'), findsOneWidget);
    expect(startButton(tester).onPressed, isNull);

    final checkbox = find.byKey(const ValueKey('render-quality-ack'));
    await tester.ensureVisible(checkbox);
    await tester.pumpAndSettle();
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(controller.warningAcknowledged, isTrue);
    expect(startButton(tester).onPressed, isNotNull);
  });

  testWidgets('muestra errores de validación y del backend al inspeccionar', (
    tester,
  ) async {
    final backend = FakeMediaBackend(
      inspectError: BackendException('El contenido es privado.'),
    );
    await pumpOpenMux(
      tester,
      profile: ioProfile(HardwareCapabilityLevel.high),
      backend: backend,
      size: const Size(1280, 1000),
    );

    await enterAndInspect(tester, 'ftp://example.com/archivo');
    expect(
      find.textContaining('Solo se admiten enlaces http:// o https://'),
      findsOneWidget,
    );
    expect(startButton(tester).onPressed, isNull);

    await enterAndInspect(tester, 'https://example.com/video');
    expect(find.text('El contenido es privado.'), findsOneWidget);
    expect(startButton(tester).onPressed, isNull);
    expect(backend.requests, isEmpty);
  });

  testWidgets(
    'cambiar a MP3 muestra bitrates y advertencia Web para 320 kbps',
    (tester) async {
      final backend = FakeMediaBackend();
      final controller = await pumpOpenMux(
        tester,
        profile: webProfile(HardwareCapabilityLevel.high),
        backend: backend,
        isWeb: true,
        size: const Size(1280, 1100),
      );
      controller.setAdvancedMode(true);
      await tester.pumpAndSettle();
      await enterAndInspect(tester, 'https://example.com/video');

      final audioSegment = find.text('Audio');
      await tester.ensureVisible(audioSegment);
      await tester.pumpAndSettle();
      await tester.tap(audioSegment);
      await tester.pumpAndSettle();

      expect(controller.exportKind, ExportKind.audioMp3);
      expect(find.text('128 kbps'), findsOneWidget);
      expect(find.text('256 kbps'), findsOneWidget);
      expect(find.text('320 kbps'), findsOneWidget);
      expect(startButton(tester).onPressed, isNotNull);

      final chip320 = find.text('320 kbps');
      await tester.ensureVisible(chip320);
      await tester.pumpAndSettle();
      await tester.tap(chip320);
      await tester.pumpAndSettle();

      expect(find.byType(WebRenderQualityAlert), findsOneWidget);
      expect(find.text('Bitrate de audio: 320 kbps'), findsOneWidget);
      expect(startButton(tester).onPressed, isNull);

      final checkbox = find.byKey(const ValueKey('render-quality-ack'));
      await tester.ensureVisible(checkbox);
      await tester.pumpAndSettle();
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final start = find.byKey(const ValueKey('start-task-button'));
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();

      // Antes de descargar se pide confirmar el nombre del archivo.
      expect(
        find.byKey(const ValueKey('download-filename-field')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('download-confirm-button')));
      await tester.pumpAndSettle();

      expect(backend.requests, hasLength(1));
      final mp3 = backend.requests.single.export as Mp3ExportConfiguration;
      expect(mp3.bitrateKbps, 320);
      expect(find.text('Audio MP3 · 320 kbps'), findsOneWidget);
    },
  );

  testWidgets(
    'modo Estándar predeterminado oculta opciones avanzadas y permite cambiar a Avanzada',
    (tester) async {
      final backend = FakeMediaBackend();
      final controller = await pumpOpenMux(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );

      expect(controller.isAdvancedMode, isFalse);
      expect(find.text('Descargar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('toggle-advanced-mode-button')),
        findsOneWidget,
      );
      expect(find.text('Contenedor de video'), findsNothing);
      expect(find.byKey(const ValueKey('batch-url-input')), findsNothing);

      await tester.ensureVisible(
        find.byKey(const ValueKey('toggle-advanced-mode-button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('toggle-advanced-mode-button')),
      );
      await tester.pumpAndSettle();

      expect(controller.isAdvancedMode, isTrue);
      expect(find.text('Contenedor de video'), findsOneWidget);
      expect(find.byKey(const ValueKey('batch-url-input')), findsOneWidget);
      expect(find.text('Iniciar tarea'), findsOneWidget);
    },
  );

  testWidgets(
    'botón de PayPal en esquina inferior derecha abre diálogo con montos 1 a 10 y personalizado',
    (tester) async {
      final backend = FakeMediaBackend();
      await pumpOpenMux(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );

      final fab = find.byKey(const ValueKey('paypal-donate-fab'));
      expect(fab, findsOneWidget);
      await tester.tap(fab);
      await tester.pumpAndSettle();

      expect(find.text('Apoyar con PayPal'), findsOneWidget);
      for (var i = 1; i <= 10; i++) {
        expect(
          find.byKey(ValueKey<String>('paypal-amount-$i')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(const ValueKey('paypal-amount-custom')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('paypal-amount-10')));
      await tester.pumpAndSettle();
      expect(find.text('Abrir PayPal (\$10 USD)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('paypal-amount-custom')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('paypal-custom-amount-field')),
        '15.50',
      );
      await tester.pumpAndSettle();
      expect(find.text('Abrir PayPal (\$15.50 USD)'), findsOneWidget);
    },
  );
}
