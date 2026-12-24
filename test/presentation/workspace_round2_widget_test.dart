import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/app.dart';
import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/media_orientation.dart';
import 'package:open_mux/features/media/domain/errors/engine_exception.dart';
import 'package:open_mux/features/settings/data/dependency_service_stub.dart';
import 'package:open_mux/features/settings/data/repositories/shared_preferences_settings_repository.dart';
import 'package:open_mux/features/settings/domain/entities/app_settings.dart';
import 'package:open_mux/features/settings/domain/services/dependency_installer.dart';
import 'package:open_mux/features/settings/presentation/state/settings_controller.dart';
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

Future<WorkspaceController> pumpWorkspace(
  WidgetTester tester, {
  required HardwareProfile profile,
  required FakeMediaBackend backend,
  FakeClipboardGateway? clipboard,
  FakeDependencyInstaller? installer,
  AppSettings settings = const AppSettings(),
  bool isWeb = false,
  Size size = const Size(1440, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller = WorkspaceController(
    hardwareService: FixedHardwareService(profile),
    backend: backend,
    clipboardGateway: clipboard,
    dependencyInstaller: installer ?? const UnsupportedDependencyInstaller(),
    settings: settings,
    isWeb: isWeb,
  );
  addTearDown(controller.dispose);

  await controller.initialize();
  await tester.pump();

  final settingsController = SettingsController(
    repository: InMemorySettingsRepository(),
    dependencyService: const UnavailableDependencyService(),
    defaults: const AppSettings(),
    initialSettings: settings,
    onSettingsChanged: controller.applySettings,
  );
  addTearDown(settingsController.dispose);
  await tester.pumpWidget(
    OpenMuxApp(controller: controller, settingsController: settingsController),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> inspectUrl(WidgetTester tester, String url) async {
  final field = find.byType(TextField).first;
  await tester.ensureVisible(field);
  await tester.enterText(field, url);
  await tester.pump();
  final button = find.text('Inspeccionar');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'portapapeles al abrir: banner no intrusivo con Colocar e Ignorar',
    (tester) async {
      final clipboard = FakeClipboardGateway(
        text: 'https://example.com/compartido',
      );
      final backend = FakeMediaBackend();
      final controller = await pumpWorkspace(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
        clipboard: clipboard,
      );

      expect(find.text('Enlace detectado en el portapapeles'), findsOneWidget);
      expect(find.text('https://example.com/compartido'), findsWidgets);
      expect(
        find.byKey(const ValueKey('use-clipboard-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('dismiss-clipboard-button')),
        findsOneWidget,
      );

      final use = find.byKey(const ValueKey('use-clipboard-button'));
      await tester.ensureVisible(use);
      await tester.tap(use);
      await tester.pumpAndSettle();

      expect(controller.urlDraft, 'https://example.com/compartido');
      expect(controller.metadata, isNotNull);
      expect(find.text('Enlace detectado en el portapapeles'), findsNothing);
      expect(backend.requests, isEmpty);
    },
  );

  testWidgets('banner Ignorar descarta la URL y no vuelve a sugerirla', (
    tester,
  ) async {
    final clipboard = FakeClipboardGateway(text: 'https://example.com/otra');
    final controller = await pumpWorkspace(
      tester,
      profile: ioProfile(HardwareCapabilityLevel.high),
      backend: FakeMediaBackend(),
      clipboard: clipboard,
    );

    final dismiss = find.byKey(const ValueKey('dismiss-clipboard-button'));
    await tester.ensureVisible(dismiss);
    await tester.tap(dismiss);
    await tester.pumpAndSettle();

    expect(controller.clipboardSuggestion, isNull);
    expect(find.text('Enlace detectado en el portapapeles'), findsNothing);

    await controller.checkClipboard();
    await tester.pumpAndSettle();
    expect(controller.clipboardSuggestion, isNull);
  });

  testWidgets(
    'input de URL: vacío muestra pegar, cualquier texto (incluidos espacios) muestra limpiar',
    (tester) async {
      final clipboard = FakeClipboardGateway(
        text: 'https://example.com/pegado',
      );
      final controller = await pumpWorkspace(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: FakeMediaBackend(),
        clipboard: clipboard,
      );

      // Al iniciar con portapapeles válido el campo sigue vacío: pegar visible.
      expect(
        find.byKey(const ValueKey('paste-clipboard-button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('clear-url-button')), findsNothing);

      final paste = find.byKey(const ValueKey('paste-clipboard-button'));
      await tester.ensureVisible(paste);
      await tester.tap(paste);
      await tester.pumpAndSettle();

      expect(controller.urlDraft, 'https://example.com/pegado');
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        'https://example.com/pegado',
      );
      expect(find.byKey(const ValueKey('clear-url-button')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('paste-clipboard-button')),
        findsNothing,
      );

      final clear = find.byKey(const ValueKey('clear-url-button'));
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(controller.urlDraft, isEmpty);
      expect(
        find.byKey(const ValueKey('paste-clipboard-button')),
        findsOneWidget,
      );

      // Espacios en blanco: el campo tiene texto, por lo que ofrece limpiar.
      final field = find.byType(TextField).first;
      await tester.enterText(field, '   ');
      await tester.pumpAndSettle();
      expect(controller.urlDraft, '   ');
      expect(find.byKey(const ValueKey('clear-url-button')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('paste-clipboard-button')),
        findsNothing,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('clear-url-button')),
      );
      await tester.tap(find.byKey(const ValueKey('clear-url-button')));
      await tester.pumpAndSettle();
      expect(controller.urlDraft, isEmpty);
      expect(
        find.byKey(const ValueKey('paste-clipboard-button')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'orientación: detecta vertical, permite cambiar a horizontal y avisa pad',
    (tester) async {
      final backend = FakeMediaBackend(metadata: verticalMetadata());
      final controller = await pumpWorkspace(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
      );
      controller.setAdvancedMode(true);
      await tester.pumpAndSettle();

      await inspectUrl(tester, 'https://example.com/vertical');

      expect(controller.detectedOrientation, DetectedOrientation.portrait);
      expect(controller.outputOrientation, OutputOrientation.original);
      expect(find.byKey(const ValueKey('smart-preset-banner')), findsOneWidget);
      expect(find.text('Preset recomendado para tu hardware'), findsOneWidget);
      expect(find.textContaining('Vertical (9:16)'), findsWidgets);
      expect(find.textContaining('1080×1920'), findsWidgets);
      expect(find.textContaining('2 pistas de audio'), findsOneWidget);

      final portraitChip = find.byKey(const ValueKey('orientation-portrait'));
      await tester.ensureVisible(portraitChip);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(portraitChip).selected, isFalse);

      final landscapeChip = find.byKey(const ValueKey('orientation-landscape'));
      await tester.ensureVisible(landscapeChip);
      await tester.tap(landscapeChip);
      await tester.pumpAndSettle();

      expect(controller.outputOrientation, OutputOrientation.landscape);
      expect(controller.orientationEffect, contains('relleno (pad)'));
      expect(tester.widget<ChoiceChip>(landscapeChip).selected, isTrue);
      expect(find.textContaining('relleno (pad)'), findsWidgets);

      final start = find.byKey(const ValueKey('start-task-button'));
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('download-confirm-button')));
      await tester.pumpAndSettle();

      final export = backend.requests.single.export as VideoExportConfiguration;
      expect(export.orientation, OutputOrientation.landscape);
      expect(export.appliesPadding, isTrue);
      expect(export.sourceWidth, 1080);
      expect(export.sourceHeight, 1920);
    },
  );

  testWidgets(
    'fallback en escritorio: ofrece descargar yt-dlp/FFmpeg y reintenta',
    (tester) async {
      final installer = FakeDependencyInstaller();
      final backend = FakeMediaBackend(
        inspectError: const BackendException(
          'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda.',
        ),
      );
      final controller = await pumpWorkspace(
        tester,
        profile: ioProfile(HardwareCapabilityLevel.high),
        backend: backend,
        installer: installer,
        settings: const AppSettings(
          workerBaseUrl: 'https://worker.example.com',
        ),
      );

      await inspectUrl(tester, 'https://example.com/video');

      expect(
        find.byKey(const ValueKey('engine-fallback-panel')),
        findsOneWidget,
      );
      final installButton = find.byKey(
        const ValueKey('install-dependencies-button'),
      );
      expect(installButton, findsOneWidget);
      expect(
        find.byKey(const ValueKey('retry-inspection-button')),
        findsOneWidget,
      );

      // Simula que tras instalar el motor local ya puede inspeccionar.
      backend.inspectError = null;
      await tester.ensureVisible(installButton);
      await tester.tap(installButton);
      await tester.pumpAndSettle();

      expect(installer.installCalls, 1);
      expect(controller.metadata?.title, 'Contenido de prueba');
      expect(controller.engineFallbackMessage, isNull);
      expect(find.byKey(const ValueKey('engine-fallback-panel')), findsNothing);
      expect(find.byKey(const ValueKey('smart-preset-banner')), findsOneWidget);
    },
  );

  testWidgets(
    'fallback en Web: sin botón de instalación y con alternativas claras',
    (tester) async {
      final installer = FakeDependencyInstaller();
      final controller = await pumpWorkspace(
        tester,
        profile: webProfile(HardwareCapabilityLevel.high),
        backend: FakeMediaBackend(
          inspectError: const BackendException('El worker no responde.'),
        ),
        installer: installer,
        isWeb: true,
      );

      await inspectUrl(tester, 'https://example.com/video');

      expect(
        find.byKey(const ValueKey('engine-fallback-panel')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('install-dependencies-button')),
        findsNothing,
      );
      expect(
        find.textContaining('No es posible instalar binarios'),
        findsOneWidget,
      );
      expect(find.textContaining('cliente de escritorio'), findsOneWidget);
      expect(find.textContaining('Cambiar la instancia'), findsOneWidget);
      expect(controller.canInstallDependencies, isFalse);
      expect(installer.installCalls, 0);
    },
  );
}
