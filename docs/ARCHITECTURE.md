# Arquitectura de Open Mux

Open Mux es una aplicación Flutter multiplataforma (Web, Windows, macOS, Linux,
Android e iOS) organizada en **Clean Architecture / MVVM** con `get_it` para
inyección de dependencias y `Riverpod` (`StateNotifier`) para el estado.

## Capas y regla de dependencias

```
lib/
├── main.dart                     # Bootstrap: setupServiceLocator → AppDependencies → ProviderScope
├── app.dart                      # MaterialApp, tema claro/oscuro y ProviderScope con sobrescritura de proveedores
├── core/
│   ├── config/                   # AppConfig (--dart-define: worker/Cobalt URLs, tokens, modo del motor)
│   ├── di/                       # service_locator.dart: get_it, AppDependencies, setupServiceLocator()
│   ├── errors/                   # error_utils.dart: describeError()
│   ├── theme/                    # app_theme.dart: Material 3 claro/oscuro
│   ├── utils/                    # format_utils.dart: formatDuration()
│   └── widgets/                  # section_card.dart, responsible_use_notice.dart
├── features/
│   ├── about/                    # Acerca de (arquitectura, motores, uso responsable)
│   ├── hardware/                 # diagnóstico, capacidades de hardware y códecs
│   │   ├── domain/               # entidades (HardwareProfile) y servicios (HardwareCapabilityService, HardwareCapabilityPolicy)
│   │   ├── data/                 # adaptadores IO/Web/stub y factorías condicionales
│   │   └── presentation/         # hardware_page, widgets (diagnóstico, matriz, chips, badge)
│   ├── media/                    # catálogo de exportación, matriz de calidad, motores
│   │   ├── domain/               # entidades (export_config, output_catalog, processing_task, quality_option, media_metadata, processing_request)
│   │   │                         # servicios (quality_matrix_builder, url_validator, batch_url_parser)
│   │   │                         # errores (engine_exception)
│   │   │                         # repositorios (task_repository)
│   │   │                         # contratos (media_engine_adapter)
│   │   ├── data/                 # motores (demo, local IO, worker HTTP, Cobalt, fallback, engine_coordinator)
│   │   │                         # repositorios (shared_preferences_task_repository)
│   │   └── presentation/         # export_options_card, metadata_preview_card, render_quality_alert, web_render_quality_alert, quality_status_badge
│   ├── settings/                 # ajustes de motor, worker/Cobalt, dependencias
│   │   ├── domain/               # entidades (app_settings, dependency_status), repositorio (settings_repository), servicio (dependency_service)
│   │   ├── data/                 # shared_preferences_settings_repository, dependency_service_io/stub/factory
│   │   └── presentation/         # settings_page, settings_controller (StateNotifier)
│   └── workspace/                # pantalla principal de trabajo
│       ├── domain/               # (reusa entidades de media)
│       ├── presentation/         # workspace_shell, workspace_page, widgets (url_input_card, tasks_panel), state (workspace_controller)
│       └── state/                # workspace_controller.dart (StateNotifier<WorkspaceState>)
├── platform/                     # adaptadores de plataforma aislados (sin lógica de dominio)
│   ├── clipboard/                # ClipboardGateway (+ IO / Web / stub)
│   ├── downloads/                # DownloadGateway (+ IO / Web / stub)
│   ├── notifications/            # NotificationGateway (+ Web / noop)
│   ├── process/                  # ProcessRunner (+ IO / stub)
│   └── share/                    # ShareGateway / ShareIntentGateway (+ IO / stub)
└── test/
    ├── app_test.dart
    ├── domain/                   # pruebas de política de hardware, matriz, tareas, validador URL
    ├── helpers/                  # dobles de prueba (FixedHardwareService, FakeMediaBackend, perfiles)
    ├── infrastructure/           # backends demo/worker, hardware IO
    └── presentation/             # controlador de pantalla principal
```

Regla: `domain` no importa Flutter, `dart:io`, `package:web` ni `http`.
`data`/`platform` implementan los contratos de `domain`. `presentation` depende
de `domain` y recibe implementaciones concretas a través de `get_it` /
`setupServiceLocator()` en `main.dart`.

## Inyección de dependencias (`get_it`)

`lib/core/di/service_locator.dart` define:

- `getIt`: instancia global de `GetIt`.
- `AppDependencies`: todas las dependencias construidas al arrancar.
- `setupServiceLocator()`: resuelve adaptadores de plataforma (importaciones
  condicionales), carga la configuración desde `--dart-define`, construye
  `EngineCoordinator` + `WorkspaceController` + `SettingsController`, registra
  singletons en `get_it` y retorna `AppDependencies`.

`main()` espera `setupServiceLocator()`, lanza
`unawaited(workspaceController.initialize())` y ejecuta
`OpenMuxApp(controller:, settingsController:)`. `app.dart` envuelve todo en
`ProviderScope` con sobrescritura de `workspaceControllerProvider` y
`settingsControllerProvider`.

## Estado (Riverpod + StateNotifier)

- `WorkspaceController extends StateNotifier<WorkspaceState>` —
  `workspaceControllerProvider`. Maneja inspección de URL, selección de opciones
  de exportación, matriz de calidad, cola FIFO de tareas, persistencia,
  reintento, cancelación, portapapeles, compartir y notificaciones.
- `SettingsController extends StateNotifier<SettingsState>` —
  `settingsControllerProvider`. Maneja modo del motor, URLs/tokens de worker y
  Cobalt, fallback, portapapeles/notificaciones, estado de dependencias y
  actualización del extractor.

Ambos se sobrescriben en `ProviderScope` dentro de `OpenMuxApp` usando las
instancias construidas por `get_it`.

## Motor de procesamiento (`MediaEngineAdapter`)

Contrato común (`id`, `name`, `kind`, `isDemo`, `capabilities`, `inspect`,
`process`, `cancel`, `dispose`) con eventos `ProcessingProgress`,
`ProcessingCompleted`, `ProcessingFailed`, `ProcessingCancelled`.

Implementaciones:

- `DemoMediaEngineAdapter`: simulación local por defecto.
- `LocalMediaEngineAdapter` (IO, escritorio): `yt-dlp` +
  `--dump-single-json` / `--progress-template`, `FFmpeg -progress pipe:1`,
  `Deno` opcional.
- `HttpWorkerMediaEngineAdapter`: worker autohospedado yt-dlp + FFmpeg; token
  como `Authorization: Bearer`.
- `CobaltMediaEngineAdapter`: instancia autohospedada de Cobalt; token como
  `Authorization: Api-Key`; metadatos sintetizados desde la URL.
- `FallbackMediaEngineAdapter`: cadena de motores con reintento ordenado.

`EngineCoordinator.build(settings)` construye la cadena según el modo:

- `auto` en escritorio: local → worker (si URL) → Cobalt (si URL) → demo.
- `auto` en Web/móvil: worker → Cobalt → demo.
- Modo explícito: ese motor y, si el fallback está activo, los demás
  configurados + demo al final.

## Adaptadores de hardware y compilación condicional

`hardware_capability_factory.dart` resuelve el adaptador en tiempo de
compilación:

```dart
export 'hardware_capability_factory_stub.dart'
    if (dart.library.io) 'hardware_capability_factory_io.dart'
    if (dart.library.js_interop) 'hardware_capability_factory_web.dart';
```

- **Web** (`_web.dart`): `WebHardwareCapabilityService` usa `package:web`
  (`navigator.hardwareConcurrency`, `navigator.deviceMemory`,
  `window.innerWidth/innerHeight/devicePixelRatio`, `MediaRecorder.isTypeSupported`,
  `MediaSource.isTypeSupported`, `HTMLVideoElement.canPlayType`) y sondea
  códecs con `navigator.mediaCapabilities.decodingInfo()` (fallback
  `MediaSource`/`canPlayType`). `dart:io` nunca entra en la compilación Web.
- **Escritorio/móvil** (`_io.dart`): `IoHardwareCapabilityService` usa
  `Platform.numberOfProcessors`, `Abi.current()`, `Platform.operatingSystem` y
  `system_info2` para RAM total/disponible, ejecutada en `Isolate.run`. Si se
  inyecta un `ProcessRunner`, consulta `ffmpeg -hide_banner -encoders` para
  detectar `libx264`/`libvpx-vp9`/`libsvtav1` → `h264`/`vp9`/`av1` y
  `libmp3lame`/`aac`/`libopus` → `mp3`/`aac`/`opus`. `package:web` nunca entra
  en la compilación IO.
- **Stub**: otros entornos lanzan `UnsupportedError`.

## Clasificación de capacidad

`HardwareCapabilityPolicy` es determinista y no depende de la plataforma:

| Nivel | Núcleos | RAM total | Consecuencia práctica |
|---|---|---|---|
| `low` | < 4 | < 8 GiB | Opciones ligeras; 720p/60 fps/320 kbps pueden advertir o bloquearse |
| `medium` | ≥ 4 | ≥ 8 GiB | 1080p y 60 fps habilitados (con advertencia en IO medio); 2K+ bloqueado |
| `high` | ≥ 8 | ≥ 16 GiB | 2K/4K/8K y 120 fps habilitados con advertencia (sin advertencia en extremo) |
| `extreme` | ≥ 16 | ≥ 32 GiB | 2K/4K/8K y 120 fps sin advertencia |

Reglas adicionales:

- Si la RAM total no es accesible: máximo `high` con ≥ 16 núcleos, `medium`
  con ≥ 8, `low` en el resto; nunca `extreme`.
- Si la RAM disponible es < 1024 MiB se degrada un nivel (`downgraded`).
- `adjustForCodecs`: si la sonda real no encontró códecs de video, degrada un
  nivel.
- **Web** usa `classifyWeb`: máximo `high`. `high` exige ≥ 8 núcleos,
  ≥ 8 GB de `deviceMemory`, `MediaRecorder` + `MediaSource` y viewport
  ≥ 1024×600. `medium` exige ≥ 4 núcleos, ≥ 4 GB y `MediaRecorder`.
  Si `navigator.deviceMemory` no existe (Firefox/Safari) se asumen 4 GB.

## Matriz de calidad

`QualityMatrixBuilder` evalúa cada opción del `OutputCatalog` y produce un
`EvaluatedQualityOption` con `enabled`, `requiresWarning`, `codecNote` y
`reason` siempre presentes. Las opciones bloqueadas nunca llevan
`requiresWarning: true`.

Catálogo:

- Contenedores: MP4, WebM, MKV, MOV.
- Códecs de video: H.264, VP9, AV1.
- Resoluciones: 360p, 480p, 720p, 1080p, 1440p (2K), 2160p (4K), 4320p (8K).
- Tasas: 30, 60 y 120 fps.
- Formatos de audio: MP3, M4A (AAC), Opus.
- Bitrates de audio: 128, 192, 256, 320 kbps.

## Flujo de la alerta Web y confirmación

1. El usuario elige opciones en `ExportOptionsCard`; el controlador rechaza
   seleccionar opciones bloqueadas.
2. `WorkspaceController.activeWarnings` reúne las opciones seleccionadas con
   `requiresWarning` (solo la dimensión activa: video o audio).
3. Si hay advertencias, `ExportOptionsCard` muestra:
   - `WebRenderQualityAlert` cuando `kIsWeb`, con motivos, recomendaciones
     específicas de navegador y casilla de confirmación;
   - `RenderQualityAlert(isWeb: false)` en escritorio/móvil.
4. `startBlockedReason` impide iniciar mientras la confirmación falte.
   `startProcessing()` vuelve a validar y devuelve `false` con `actionError`.
5. Cualquier cambio de selección o de tipo de exportación reinicia la
   confirmación. Tras iniciar una tarea también se reinicia.

## Ciclo de vida de tareas

```
queued ──► analyzing ──► processing ──► completed
   │            │              │
   ├────────────┴──────────────┼──────► failed
   └───────────────────────────┴──────► cancelled
```

- `ProcessingTaskStatus.canTransitionTo` permite repetir el mismo estado activo
  (eventos de progreso) y prohíbe cualquier transición desde un estado terminal.
- `WorkspaceController` escucha el `Stream<ProcessingEvent>` del backend,
  actualiza `status`, `progress` (0.0–1.0), `statusMessage`, `errorMessage` y
  `outputLocation`; ignora eventos tardíos.
- Si el stream termina sin evento terminal, la tarea se marca `failed` con un
  mensaje legible. Los errores del stream se traducen con `describeError`.
- Cancelar una tarea activa cancela la suscripción, la marca `cancelled` y
  llama a `backend.cancel(taskId)` (best-effort).
- La cola es secuencial FIFO, persiste mediante `TaskRepository`
  (SharedPreferences JSON; en memoria como fallback), y las tareas activas al
  recargar se marcan falladas con mensaje de reintento.

## Cola persistente y deduplicación

- `TaskRepository` abstrae la persistencia; `SharedPreferencesTaskRepository`
  guarda la cola como JSON en `SharedPreferences`; `InMemoryTaskRepository` se
  usa en pruebas y como fallback.
- `BatchUrlParser` normaliza, valida (`UrlValidator`) y deduplica enlaces de
  lotes pegados por el usuario, frente al lote actual, tareas existentes y la
  inspección en curso.
- `WorkspaceController.addBatchFromText` / `startBatchProcessing` crean una
  tarea por enlace aceptado con la configuración de salida elegida.

## Estrategia de procesamiento real por plataforma

El navegador no puede ejecutar binarios nativos (FFmpeg, yt-dlp) ni eludir CORS
o restricciones de descarga, por lo que **Web delega siempre en un worker
externo** que implemente el protocolo REST. La UI y la matriz de calidad siguen
funcionando en Web aunque no haya worker (modo demo).

- **Web**: worker remoto o Cobalt, CORS configurado, URLs de salida accesibles
  o descargables.
- **Escritorio (Windows/macOS/Linux)**: adaptador nativo IO que ejecuta
  FFmpeg/yt-dlp mediante `Process.start`, traduciendo stdout/stderr a eventos
  de progreso y respetando el mismo contrato.
- **Móvil (Android/iOS)**: worker remoto o plugins/canales de plataforma
  (FFmpeg compilado, descargas en segundo plano, notificaciones y límites de
  batería/red).

## Interfaz responsive

- `WorkspaceShell`: barra lateral fija a partir de 900 px de ancho; por abajo
  usa `AppBar` + `NavigationBar` inferior.
- `WorkspacePage`: dos columnas (7/5) a partir de 1180 px; una columna en
  tamaños menores. Contenido máximo 1500 px.
- Secciones: enlace, metadatos, formato de salida, alerta de calidad, tareas y
  hardware. En móvil se apilan en ese orden.
- Tema Material 3 claro/oscuro con `ColorScheme.fromSeed` y
  `ThemeMode.system`. Todo el texto de UI está en español.

## Backend opcional (`backend/`)

La carpeta `backend/` contiene la especificación de referencia de un backend
autohospedado: `docker-compose.yml` (worker + Cobalt opcional),
`.env.example`, esbozo de worker HTTP (FastAPI/yt-dlp/FFmpeg) y la guía de
endpoints REST (`/v1/health`, `/v1/inspect`, `/v1/jobs`, WebSocket opcional).
Consulta `backend/README.md` y `docs/WORKER_PROTOCOL.md`.