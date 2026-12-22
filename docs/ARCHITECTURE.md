# Arquitectura de Open Mux

Open Mux es una aplicación Flutter multiplataforma (Web, Windows, macOS, Linux,
Android e iOS) organizada en capas con dependencias explícitas y sin paquetes de
gestión de estado externos: el estado se modela con `ChangeNotifier` y se inyecta
por constructor.

## Capas y regla de dependencias

```
lib/
├── main.dart                     # Bootstrap: AppConfig → adaptadores → controlador → app
├── app.dart                      # MaterialApp, tema claro/oscuro y shell responsive
├── core/
│   ├── app_config.dart           # OPEN_MUX_WORKER_URL (--dart-define)
│   ├── error_utils.dart          # describeError(): errores legibles
│   └── format_utils.dart         # formatDuration()
├── domain/
│   ├── entities/
│   │   ├── hardware_profile.dart
│   │   ├── quality_option.dart
│   │   ├── output_catalog.dart
│   │   ├── output_quality_matrix.dart
│   │   ├── media_metadata.dart
│   │   ├── export_config.dart
│   │   ├── processing_request.dart
│   │   └── processing_task.dart
│   ├── errors/backend_exception.dart
│   ├── repositories/media_processing_backend.dart
│   └── services/
│       ├── hardware_capability_service.dart
│       ├── hardware_capability_policy.dart
│       ├── quality_matrix_builder.dart
│       └── url_validator.dart
├── infrastructure/
│   ├── hardware/
│   │   ├── hardware_capability_factory.dart      # export condicional
│   │   ├── hardware_capability_factory_stub.dart
│   │   ├── hardware_capability_factory_io.dart
│   │   ├── hardware_capability_factory_web.dart
│   │   ├── io_hardware_capability_service.dart
│   │   └── web_hardware_capability_service.dart
│   └── media/
│       ├── demo_media_processing_backend.dart
│       ├── http_worker_media_processing_backend.dart
│       └── media_processing_factory.dart
└── presentation/
    ├── state/workspace_controller.dart
    ├── theme/app_theme.dart
    ├── screens/ (workspace_shell, workspace_page, hardware_page, about_page)
    └── widgets/ (export_options_card, metadata_preview_card, url_input_card,
                  tasks_panel, hardware_summary_card, hardware_diagnostic_card,
                  quality_matrix_view, quality_status_badge, capability_level_badge,
                  render_quality_alert, web_render_quality_alert,
                  responsible_use_notice, section_card)
```

Regla: `domain` no importa Flutter, `dart:io`, `package:web` ni `http`.
`infrastructure` implementa los contratos de `domain`. `presentation` depende de
`domain` y recibe implementaciones concretas solo a través de `main.dart`.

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
  `MediaSource.isTypeSupported`, `HTMLVideoElement.canPlayType`). `dart:io`
  nunca entra en la compilación Web.
- **Escritorio/móvil** (`_io.dart`): `IoHardwareCapabilityService` usa
  `Platform.numberOfProcessors`, `Abi.current()`, `Platform.operatingSystem` y
  `system_info2` para RAM total/disponible, ejecutada en `Isolate.run`. Cada
  sonda está protegida: si falla devuelve `null` y la clasificación sigue siendo
  conservadora. `package:web` nunca entra en la compilación IO.
- **Stub**: otros entornos lanzan `UnsupportedError` al crear el servicio.

### Clasificación de capacidad

`HardwareCapabilityPolicy` es determinista y no depende de la plataforma:

| Nivel | Núcleos | RAM total | Consecuencia práctica |
|---|---|---|---|
| `low` | < 4 | < 8 GiB | Opciones ligeras; 720p/60 fps/320 kbps pueden advertir o bloquearse |
| `medium` | ≥ 4 | ≥ 8 GiB | 1080p y 60 fps habilitados (con advertencia en IO medio); 2K+ bloqueado |
| `high` | ≥ 8 | ≥ 16 GiB | 2K/4K/8K y 120 fps habilitados con advertencia (sin advertencia en extremo) |
| `extreme` | ≥ 16 | ≥ 32 GiB | 2K/4K/8K y 120 fps sin advertencia |

Reglas adicionales:

- Si la RAM total no está accesible: máximo `high` con ≥ 16 núcleos, `medium`
  con ≥ 8, `low` en el resto; nunca `extreme`.
- Si la RAM disponible es < 1024 MiB se degrada un nivel (`downgraded`).
- **Web** usa `classifyWeb`: máximo `high`. `high` exige ≥ 8 núcleos,
  ≥ 8 GB de `deviceMemory`, `MediaRecorder` + `MediaSource` y viewport
  ≥ 1024×600. `medium` exige ≥ 4 núcleos, ≥ 4 GB y `MediaRecorder`.
  Si `navigator.deviceMemory` no existe (Firefox/Safari) se asumen 4 GB.

## Matriz de calidad

`QualityMatrixBuilder` evalúa cada opción del `OutputCatalog` y produce un
`EvaluatedQualityOption` con `enabled`, `requiresWarning` y `reason` siempre
presentes. Las opciones bloqueadas nunca llevan `requiresWarning: true`.

Catálogo:

- Contenedores: MP4, WebM, MKV, MOV.
- Resoluciones: 360p, 480p, 720p, 1080p, 1440p (2K), 2160p (4K), 4320p (8K).
- Tasas: 30, 60 y 120 fps.
- MP3 CBR: 128, 192, 256 y 320 kbps.

Resumen de reglas (detalle exacto en
`lib/domain/services/quality_matrix_builder.dart`):

| Opción | Web | Escritorio/móvil |
|---|---|---|
| 360p / 480p | Habilitadas sin advertencia | Habilitadas sin advertencia |
| 720p | Sin advertencia en `medium`/`high`; advierte en `low` | Sin advertencia en `medium`+; advierte en `low` |
| 1080p | Requiere `medium`; **siempre advierte** en Web | Requiere `medium`; advierte en `medium`, limpia en `high`+ |
| 2K / 4K | Requieren `high`; **siempre advierten** en Web | Requieren `high`; advierten salvo `extreme` |
| 8K | **Siempre bloqueada** en Web con motivo explícito | Requiere `high`; advierte salvo `extreme` |
| 60 fps | Requiere `medium`; **siempre advierte** en Web | Requiere `medium`; advierte en `medium`, limpia en `high`+ |
| 120 fps | **Siempre bloqueada** en Web con motivo explícito | Requiere `high`; advierte salvo `extreme` |
| MP3 128/192/256 | Habilitadas sin advertencia | Habilitadas sin advertencia |
| MP3 320 | **Siempre advierte** en Web | Advierte en `low`; limpia en `medium`+ |
| MKV / MOV | **Siempre advierten** en Web (soporte nativo limitado) | Sin advertencia |
| WebM | Advierte en Web si el navegador no reporta capacidades WebM | Sin advertencia |
| MP4 | Sin advertencia | Sin advertencia |

Los valores por defecto son conservadores: MP4, la mejor resolución habilitada
sin advertencia (1080p en perfiles altos IO; 720p en Web `high`; 480p en
perfiles bajos), 30 fps y MP3 192 kbps.

## Flujo de la alerta Web y confirmación

1. El usuario elige opciones en `ExportOptionsCard`; el controlador rechaza
   seleccionar opciones bloqueadas.
2. `WorkspaceController.activeWarnings` reúne las opciones seleccionadas con
   `requiresWarning` (solo la dimensión activa: video o MP3).
3. Si hay advertencias, `ExportOptionsCard` muestra:
   - `WebRenderQualityAlert` cuando `kIsWeb`/controlador Web, con motivos,
     recomendaciones específicas de navegador y casilla de confirmación;
   - `RenderQualityAlert(isWeb: false)` en escritorio/móvil.
4. `startBlockedReason` impide iniciar mientras `requiresWarningConfirmation`
   sea `true`. `startProcessing()` vuelve a validar y devuelve `false` con
   `actionError` si falta la confirmación.
5. Cualquier cambio de selección o de tipo de exportación reinicia la
   confirmación. Tras iniciar una tarea también se reinicia, de modo que cada
   ejecución con opciones pesadas exige confirmar de nuevo.

El widget reutilizable `RenderQualityAlert` no depende de `kIsWeb`; el wrapper
`WebRenderQualityAlert` fija `isWeb: true`.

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
  actualiza `status`, `progress` (0.0–1.0, mostrado como porcentaje),
  `statusMessage`, `errorMessage` y `outputLocation`; ignora eventos tardíos.
- Si el stream termina sin evento terminal, la tarea se marca `failed` con un
  mensaje legible. Los errores del stream se traducen con `describeError`.
- Cancelar una tarea activa cancela la suscripción, la marca `cancelled` y
  llama a `backend.cancel(taskId)` (best-effort).

## Backends multimedia

Contrato: `MediaProcessingBackend` (`name`, `isDemo`, `inspect`, `process`,
`cancel`, `dispose`). Eventos: `ProcessingProgress`, `ProcessingCompleted`,
`ProcessingFailed`, `ProcessingCancelled`.

- `DemoMediaProcessingBackend`: simulador local. `inspect` devuelve metadatos
  sintéticos; `process` emite `analyzing`, progreso creciente y `completed` con
  una ubicación `demo://resultados/...`. Se marca como demo en la UI y en las
  tareas. No descarga ni transcodifica nada.
- `HttpWorkerMediaProcessingBackend`: cliente REST para un worker externo.
  Protocolo en [WORKER_PROTOCOL.md](WORKER_PROTOCOL.md). Timeout de peticiones
  (30 s), polling configurable (900 ms por defecto), cancelación `DELETE`
  best-effort, errores HTTP/JSON traducidos a mensajes legibles.
- `createMediaProcessingBackend(AppConfig)` elige el worker HTTP si
  `--dart-define=OPEN_MUX_WORKER_URL` es una URL `http(s)` válida; en caso
  contrario usa el simulador.

## Estrategia de procesamiento real por plataforma

El navegador no puede ejecutar binarios nativos (FFmpeg, yt-dlp) ni eludir CORS
o restricciones de descarga, por lo que **Web delega siempre en un worker
externo** que implemente el protocolo REST. La UI y la matriz de calidad siguen
funcionando en Web aunque no haya worker (modo demo).

- **Web**: worker remoto (contenedor con FFmpeg + yt-dlp u otra herramienta
  autorizada), CORS configurado, URLs de salida accesibles o descargables.
  Alternativas ligeras en navegador (`MediaRecorder`/WebCodecs) quedan como
  líneas futuras y no sustituyen la exportación fiable a MP4/MKV/MP3.
- **Escritorio (Windows/macOS/Linux)**: adaptador nativo futuro que ejecute
  FFmpeg/yt-dlp mediante `Process.start`, traduciendo stdout/stderr a eventos de
  progreso y respetando el mismo contrato. El hardware real se clasifica con el
  adaptador IO ya incluido.
- **Móvil (Android/iOS)**: adaptador futuro basado en worker remoto o en
  plugins/canales de plataforma (FFmpeg compilado, descargas en segundo plano,
  notificaciones y límites de batería/red). El adaptador IO ya clasifica CPU/RAM.
- **Seguridad**: validar URLs (sin credenciales incrustadas), aplicar listas de
  permitidos y políticas anti-SSRF en el worker, limitar tamaño/duración y no
  almacenar contenido de terceros más de lo necesario.

## Interfaz responsive

- `WorkspaceShell`: barra lateral fija de 252 px a partir de 900 px de ancho;
  por debajo usa `AppBar` + `NavigationBar` inferior.
- `WorkspacePage`: dos columnas (7/5) a partir de 1180 px; una columna en
  tamaños menores. Contenido máximo 1500 px.
- Secciones: enlace, metadatos, formato de salida, alerta de calidad, tareas y
  hardware. En móvil se apilan en ese orden.
- Tema Material 3 claro/oscuro con `ColorScheme.fromSeed` y
  `ThemeMode.system`. Todo el texto de UI está en español.
