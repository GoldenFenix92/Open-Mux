# Pruebas y checklist de verificación

## Comandos

```bash
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release
```

Para probar el worker real durante el desarrollo:

```bash
flutter run -d web-server --web-port 5123 --web-hostname localhost \
  --dart-define=OPEN_MUX_WORKER_URL=https://worker.example.com/api
```

## Pruebas automatizadas

`flutter test` ejecuta las pruebas de dominio, adaptadores, backends con
`MockClient`, controlador de pantalla principal y widgets:

| Archivo | Qué cubre |
|---|---|
| `test/domain/url_validator_test.dart` | URLs `http(s)` válidas, espacios, entradas vacías, esquemas prohibidos, host inválido y credenciales incrustadas |
| `test/domain/hardware_capability_policy_test.dart` | Umbrales IO (`low`/`medium`/`high`/`extreme`), límites exactos, degradación por RAM disponible < 1 GB, memoria desconocida, clasificación Web conservadora (nunca `extreme`, `deviceMemory` ausente = 4 GB, viewport/capacidades) |
| `test/domain/quality_matrix_builder_test.dart` | Las 24 opciones (video + audio) siempre tienen `enabled`, `requiresWarning`, `codecNote` y `reason`; opciones bloqueadas nunca advierten; reglas IO para perfiles bajo/medio/alto/extremo; reglas Web (8K y 120 fps bloqueados; 1080p/2K/4K/60 fps/320 kbps/MKV/MOV advierten; WebM sin soporte advierte); evaluación de códecs de audio (MP3/M4A/Opus) contra códecs probeados |
| `test/domain/processing_task_test.dart` | Transiciones permitidas del ciclo de vida, estados terminales sin salida, `progressPercent` y `copyWith` |
| `test/infrastructure/demo_media_processing_backend_test.dart` | Inspección sintética, título por defecto, secuencia `analyzing` → progreso creciente → `completed`, cancelación y `dispose` |
| `test/infrastructure/http_worker_media_processing_backend_test.dart` | `POST v1/inspect`, errores HTTP/JSON, creación de trabajo con el JSON de `ProcessingRequest` (incl. `video_codec` y nombre de salida con códec), polling hasta completar con URL relativa resuelta, estados `failed`, rechazo del POST, falta de `job_id`, `DELETE` al cancelar y cancelación previa |
| `test/infrastructure/io_hardware_capability_service_test.dart` | Adaptador IO real en la VM: la factoría devuelve `IoHardwareCapabilityService`, lectura de CPU/SO/arquitectura/RAM del anfitrión y coherencia con `HardwareCapabilityPolicy.classifyIo` |
| `test/presentation/workspace_controller_test.dart` | Inicialización, defaults seguros, refresco y errores de hardware, validación/inspección, respuestas obsoletas, selección y rechazo de opciones bloqueadas, advertencias Web, confirmación obligatoria y su reinicio, inicio de video/MP3, ciclo de vida de tareas, errores del stream, cancelación, limpieza y `dispose` |
| `test/app_test.dart` | Widgets: navegación móvil (NavigationBar) y escritorio (barra lateral), flujo inspeccionar → iniciar → progreso → completar, `WebRenderQualityAlert` con casilla que habilita el inicio y se reinicia tras iniciar, alerta no-Web para 4K, errores de validación/backend visibles, cambio a Audio 320 kbps con alerta Web y creación de la petición |

Los dobles de prueba (`FixedHardwareService`, `FakeMediaBackend`, perfiles
sintéticos) están en `test/helpers/test_doubles.dart`.

## Checklist manual

### Web (Chrome/Chromium/Brave, escritorio)

- [ ] `flutter run -d web-server --web-port 5123 --web-hostname localhost`
  arranca sin errores y se abre en `http://localhost:5123` en Brave.
- [ ] En la pantalla **Trabajo** aparece el aviso de uso responsable.
- [ ] Pulsar «Inspeccionar» con el campo vacío muestra «Ingresa un enlace para
  inspeccionar.»; con `ftp://…` muestra que solo se admiten `http(s)`.
- [ ] Pegar una URL válida y pulsar «Inspeccionar» muestra metadatos de ejemplo
  (título, autor, duración, formatos).
- [ ] La tarjeta **Hardware detectado** muestra el nivel web (máximo «Alta»).
- [ ] En **Hardware** se ven CPU, RAM reportada, ventana, DPR, capacidades de
  medios, códecs detectados y notas; la matriz lista las opciones con estado y
  motivo.
- [ ] 4320p (8K) y 120 fps aparecen como «Bloqueada» y no se pueden seleccionar.
- [ ] En **Video**, seleccionar 1080p (o 2K/4K/60 fps/MKV/MOV) muestra la
  alerta de calidad de renderizado en Web con motivos, recomendaciones y
  casilla; «Iniciar tarea» queda deshabilitado y se explica el motivo.
- [ ] Marcar la casilla habilita «Iniciar tarea»; al pulsarla se crea una tarea
  «Demo» y la casilla vuelve a quedar desmarcada.
- [ ] Cambiar de opción advertida a otra sin advertencia (por ejemplo 1080p →
  720p) oculta la alerta y limpia la confirmación.
- [ ] En **Audio**, 128/192/256 kbps no advierten; 320 kbps muestra la alerta
  Web y exige confirmación.
- [ ] La tarea demo recorre «Analizando» → «Procesando» con porcentaje creciente
  → «Completada» al 100 % y muestra la salida `demo://resultados/...` con la
  nota de que no se descargó un archivo real.
- [ ] Cancelar una tarea activa la marca «Cancelada»; «Limpiar» elimina las
  tareas terminadas.
- [ ] Redimensionar a menos de 900 px cambia a `AppBar` + `NavigationBar`
  inferior; a partir de 1180 px de contenido la pantalla de Trabajo usa dos
  columnas. No hay desbordamientos visibles.
- [ ] Con `--dart-define=OPEN_MUX_WORKER_URL=...` el chip de motor muestra el
  motor activo y las peticiones van al worker configurado.

### Ajustes > Dependencias

- [ ] Al abrir Ajustes se comprueban yt-dlp, FFmpeg y Deno (en escritorio con
  los binarios en PATH se ven disponibles; en Web/móvil son «No aplica»).
- [ ] El botón «Actualizar extractor (yt-dlp -U)» está habilitado solo cuando
  yt-dlp está disponible y se puede actualizar.
- [ ] Cambiar el modo del motor, las URLs de worker/Cobalt y el fallback se
  reflejan en la cadena resumen y en el chip de motor de la pantalla principal.

### Escritorio (Windows/macOS/Linux)

- [ ] `flutter run -d windows` (o `macos`/`linux`) arranca con el toolchain
  nativo instalado.
- [ ] El diagnóstico muestra SO, arquitectura, núcleos y RAM reales del equipo
  (o una nota conservadora si la RAM no está accesible); el nivel coincide con
  los umbrales documentados.
- [ ] En un perfil `high` de escritorio, 2K/4K/8K y 120 fps se habilitan con
  advertencia y `RenderQualityAlert` no-Web pide confirmación; en `extreme`
  se habilitan sin advertencia.
- [ ] En un perfil `low`, 1080p/2K/4K/8K y 60/120 fps aparecen bloqueados;
  720p y MP3 320 advierten; los valores por defecto son 480p/30 fps/192 kbps.
- [ ] Si la RAM disponible baja de 1 GB, el nivel se degrada y se explica en
  las notas del diagnóstico.
- [ ] El flujo de tareas demo funciona igual que en Web.

### Móvil (Android/iOS)

- [ ] La navegación inferior aparece en vertical y la interfaz no se desborda
  en pantallas estrechas (360–390 px de ancho lógico).
- [ ] El diagnóstico identifica el entorno como móvil, con núcleos y RAM del
  dispositivo; se muestra la nota sobre batería y temperatura.
- [ ] Rotar el dispositivo y cambiar entre tema claro/oscuro mantiene la
  interfaz legible.

### Integración con worker externo

- [ ] El worker responde a `OPTIONS` con las cabeceras CORS necesarias para el
  origen de la app.
- [ ] `POST /v1/inspect` devuelve metadatos que se muestran correctamente.
- [ ] `POST /v1/jobs` devuelve `job_id` y `GET /v1/jobs/{id}` refleja el progreso
  en la tarjeta de tarea; al completar se muestra `output_url`.
- [ ] Un estado `failed` con `error` legible muestra el mensaje en la tarjeta.
- [ ] Cancelar envía `DELETE /v1/jobs/{id}` y detiene el polling.
- [ ] Si el worker está caído o devuelve HTTP 5xx/JSON inválido, la UI muestra
  un error comprensible y no se bloquea.
- [ ] El worker rechaza esquemas distintos de `http(s)`, hosts no permitidos e
  IPs privadas (prueba anti-SSRF).

### Calidad de código y documentación

- [ ] `flutter analyze --no-pub` termina sin incidencias.
- [ ] `flutter test --no-pub` pasa al 100 %.
- [ ] `flutter build web --release` (y la compilación de escritorio cuando haya
  toolchain) termina correctamente.
- [ ] `README.md`, `LICENSE` y `docs/` están en UTF-8 sin caracteres corruptos.
- [ ] No se han añadido anuncios, rastreadores, marcas comerciales ni
  dependencias de monetización.

## Próximos pasos de prueba cuando se añadan backends nativos

- Pruebas de integración con un worker de referencia en contenedor (Docker
  Compose + FFmpeg/yt-dlp) y un conjunto de medios de prueba propios.
- Pruebas de backend nativo de escritorio simulando procesos y errores.
- Pruebas en dispositivos móviles reales con `integration_test` para descargas
  en segundo plano, interrupciones de red y límites de batería.
- Análisis estático adicional (`dart format --output=none --set-exit-if-changed`),
  cobertura y compilación Wasm (`flutter build web --wasm`).