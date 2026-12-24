# Open Mux

**Open Mux** es una aplicación y sitio web open source (MIT) hecho con Flutter
para **inspeccionar enlaces, descargar y convertir contenido multimedia**:
exportación de video en varios contenedores, resoluciones y tasas de cuadros,
conversión a MP3/M4A/Opus, análisis de capacidad del hardware, matriz de
calidades y una alerta específica de calidad de renderizado en Web.

Es una herramienta técnica neutral: no incluye anuncios, rastreadores, marcas
comerciales de terceros ni funciones de monetización. Funciona en **Web,
Windows, macOS, Linux, Android e iOS** a partir del mismo código.

> **Estado del backend:** en escritorio (Windows/Linux/macOS) utiliza el
> **motor local** (`yt-dlp` + `FFmpeg`, con descarga bajo demanda) o motores
> remotos configurables (`Worker HTTP`, `Cobalt` u `OmniRoute`). En **Web,
> Android e iOS** el procesamiento real se realiza mediante un **worker HTTP**
> (`backend/worker/main.py` o `--dart-define=OPEN_MUX_WORKER_URL=...`, ver
> [docs/WORKER_PROTOCOL.md](docs/WORKER_PROTOCOL.md)), **Cobalt** u **OmniRoute**.

## Arquitectura (resumen)

Open Mux sigue **Clean Architecture / MVVM** con `get_it` para inyección de
dependencias y `Riverpod` (`StateNotifier`) para el estado:

- `lib/core/` — configuración, DI (`service_locator`), errores, tema, utilidades y widgets compartidos.
- `lib/features/` — funcionalidades por dominio: `about`, `hardware`, `media`, `settings`, `workspace`.
- `lib/platform/` — adaptadores de plataforma aislados: `process`, `downloads`, `clipboard`, `notifications`, `share`.
- `test/` — pruebas unitarias y de widget.

Los adaptadores de plataforma usan importaciones condicionales, de modo que **Web nunca importa `dart:io`**. Las URLs y tokens del worker/Cobalt son configurables desde Ajustes (nunca hardcodeados).

## Uso responsable

Open Mux no aloja contenido. Descarga o procesa **únicamente contenido propio o
para el que tengas autorización**; respeta los derechos de autor y los términos
de uso de cada plataforma. La persona usuaria es responsable del uso que haga de
la aplicación. Este aviso aparece en la interfaz y se amplía en
[docs/RESPONSIBLE_USE.md](docs/RESPONSIBLE_USE.md).

## Funcionalidades

- **Inspección de enlace**: validación sintáctica `http(s)` (sin credenciales
  incrustadas), metadatos (título, autor, duración, miniatura, plataforma y
  formatos disponibles) y errores legibles.
- **Exportación de video**: contenedores MP4, WebM, MKV y MOV; códecs H.264,
  VP9 y AV1; resoluciones 360p, 480p, 720p, 1080p, 1440p (2K), 2160p (4K) y
  4320p (8K); tasas de 30, 60 y 120 fps.
- **Extracción de audio**: MP3 CBR a 128/192/256/320 kbps, M4A (AAC) y Opus.
- **Modos de interfaz Estándar y Avanzada:** modo **Estándar** predeterminado con selección rápida Video/Audio y configuración automática según el dispositivo; modo **Avanzada** con control completo de códecs, resoluciones, FPS, orientación y lotes.
- **Temas Material 3 (`ThemeConfigService`):** modos Light y Dark con 4 variantes cada uno, más modo **Personalizado** con editor de colores por elemento, vista previa en vivo y validación de contraste WCAG 2.1.
- **Motores (`MediaEngineAdapter`) y escritorio (`DesktopPlatformAdapter`):** motor local en Windows/Linux (`WindowsEngineAdapter` / `LinuxEngineAdapter` con `yt-dlp` + `FFmpeg` bajo demanda), worker HTTP autohospedado, Cobalt, OmniRoute y cadena de fallback.
- **Seguridad y releases:** verificación SHA-256 en el primer arranque y bajo demanda (`Ajustes > Seguridad`), plantilla CI nativa Windows/Linux en `docs/ci/release.yml` (copiar a `.github/workflows/release.yml` con permiso `workflow`), firma Authenticode/GPG opcional y [CHANGELOG.md](CHANGELOG.md). Ver [docs/RELEASE_AND_SECURITY.md](docs/RELEASE_AND_SECURITY.md).
- **Apoyo voluntario:** botón flotante opcional de PayPal (\$1–\$10 USD o monto personalizado) sin desbloqueo de funciones ni rastreo.
- **Ajustes > Dependencias:** estado y versión de yt-dlp, FFmpeg y Deno; acción
  de actualizar extractor (`yt-dlp -U`) en escritorio.
- **Análisis de hardware** (`HardwareCapabilityService`) con adaptadores por
  entorno:
  - Escritorio/móvil: núcleos de CPU, RAM total y disponible, SO y arquitectura
    → nivel `low` / `medium` / `high` / `extreme`; sondeo de códecs con
    `ffmpeg -encoders`.
  - Web: señales conservadoras del navegador (`hardwareConcurrency`,
    `deviceMemory` si existe, viewport/DPR y capacidades
    `MediaRecorder`/`MediaSource`/`HTMLVideo`) + sondeo de códecs con
    `navigator.mediaCapabilities` → máximo `high`.
- **Matriz de calidad**: cada opción expone `enabled`, `requiresWarning`,
  `codecNote` y `reason`; las opciones bloqueadas nunca llevan advertencia.
- **Alerta de calidad de renderizado en Web**: componente reutilizable
  (`WebRenderQualityAlert` / `RenderQualityAlert`) que explica los riesgos,
  sugiere reducir resolución/fps, elegir un perfil más ligero o usar
  escritorio/worker dedicado, y exige confirmación antes de iniciar.
- **Cola de tareas persistente**: estados `queued`, `analyzing`, `processing`,
  `completed`, `failed`, `cancelled`; progreso porcentual, mensaje de estado,
  cancelación, errores legibles, reintento, deduplicación de lotes y
  persistencia en `SharedPreferences`.
- **Interfaz responsive/adaptive** en español: barra lateral en escritorio/Web
  (≥ 900 px), navegación inferior en móvil, dos columnas en pantallas anchas
  (≥ 1180 px), tema claro/oscuro del sistema.
- **Portapapeles y compartir:** detección de enlaces en el portapapeles,
  sugestión al usuario, hoja de compartir del sistema (móvil) y Web Share API.

## Inicio rápido

Requisitos: Flutter 3.41+ (Dart 3.11+, restricción `sdk: ^3.11.3`). Para Web,
Chrome/Chromium o Brave; para escritorio/móvil, el toolchain habitual de cada
plataforma (Visual Studio en Windows, Xcode en macOS/iOS, Android SDK, etc.).

```bash
git clone https://github.com/GoldenFenix92/Open-Mux.git
cd Open-Mux
git checkout debug        # rama de desarrollo; main es la rama estable
flutter pub get
```

### Web (recomendado para pruebas)

```bash
# Servidor de desarrollo (abra http://localhost:5123 en Brave/Chrome):
flutter run -d web-server --web-port 5123 --web-hostname localhost

# Con worker real:
flutter run -d web-server --web-port 5123 --web-hostname localhost \
  --dart-define=OPEN_MUX_WORKER_URL=http://localhost:8000/api

# Compilación de producción:
flutter build web --release
```

> **Nota Brave:** el lanzamiento directo con `flutter run -d chrome` y Brave
> falla en este entorno. Usa `-d web-server` y abre el puerto indicado en
> Brave manualmente. La variable `CHROME_EXECUTABLE` puede apuntar a
> `C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe`.

### Escritorio

```bash
flutter run -d windows    # o macos / linux
flutter build windows --release
```

### Móvil

```bash
flutter run -d <dispositivo_o_emulador>
flutter build apk --release
flutter build ios --release   # requiere macOS/Xcode
```

El mismo `--dart-define=OPEN_MUX_WORKER_URL=...` funciona en cualquier
plataforma destino (por ejemplo, `flutter build web --dart-define=...`).

> **Nota Android:** si Gradle falla por incompatibilidad con la versión de Java
> instalada, usa un JDK 17–24 (por ejemplo, configurando
> `org.gradle.java.home`) o actualiza el Gradle wrapper del proyecto a una
> versión compatible.

## Procesamiento real: motores y worker

El contrato de dominio es `MediaEngineAdapter` (`inspect`, `process`,
`cancel`, `dispose`). Implementaciones:

- `DemoMediaEngineAdapter`: simulador local por defecto (marcado como
  «Demo»; salida `demo://resultados/...`).
- `LocalMediaEngineAdapter`: escritorio con `yt-dlp` (`--dump-single-json`,
  `--progress-template`), `FFmpeg` (`-progress pipe:1`) y `Deno` opcional.
- `HttpWorkerMediaEngineAdapter`: cliente REST para un worker autohospedado
  (`POST v1/inspect`, `POST v1/jobs`, `GET v1/jobs/{id}` con polling,
  `DELETE v1/jobs/{id}` para cancelar). Token como `Bearer`.
- `CobaltMediaEngineAdapter`: instancia autohospedada de Cobalt; token como
  `Api-Key`; metadatos sintetizados desde la URL.
- `FallbackMediaEngineAdapter`: cadena de motores con reintento ordenado.

El contrato HTTP completo, CORS, manejo de errores, seguridad/SSRF y un esbozo
de worker con FFmpeg/yt-dlp están en
[docs/WORKER_PROTOCOL.md](docs/WORKER_PROTOCOL.md) y en la carpeta
`backend/` (Docker Compose + `.env.example` + esbozo de worker).

### Cómo se conecta la extracción/transcodificación

- **Web**: el navegador no ejecuta binarios nativos ni elude CORS. La UI valida
  y configura la tarea; el worker/Cobalt externo inspecciona, descarga y
  transcodifica y devuelve progreso y una URL de salida. Sin worker, Web usa
  el modo demo.
- **Escritorio**: el adaptador IO funciona de forma nativa con `yt-dlp` y
  `FFmpeg` mediante `Process.run`/`Process.start`. Instala los binarios y
  añádelos al PATH; su estado se verifica en Ajustes > Dependencias.
- **Móvil**: el adaptador IO clasifica CPU/RAM. Para procesar en el dispositivo
  se puede usar un worker remoto o canales/plugins nativos con FFmpeg y
  descargas en segundo plano, respetando batería, red y políticas de la tienda.

## Estrategia de motores (`EngineCoordinator`)

- `auto` en escritorio: local → worker (si hay URL) → Cobalt (si hay URL) → demo.
- `auto` en Web/móvil: worker → Cobalt → demo.
- Un modo explícito (`demo`/`local`/`worker`/`cobalt`) usa ese motor y, si el
  fallback está activo, añade los demás motores configurados y la demo como
  último recurso.

Configura el modo y las URLs en Ajustes > Motor de procesamiento.

## Análisis de hardware y matriz de calidad

Umbrales de escritorio/móvil:

| Nivel | Núcleos | RAM total |
|---|---|---|
| `low` | < 4 | < 8 GiB |
| `medium` | ≥ 4 | ≥ 8 GiB |
| `high` | ≥ 8 | ≥ 16 GiB |
| `extreme` | ≥ 16 | ≥ 32 GiB |

- Sin RAM accesible: máximo `high` (≥ 16 núcleos), `medium` (≥ 8), `low` (resto).
- RAM disponible < 1024 MiB: se degrada un nivel.
- Web: `high` solo con ≥ 8 núcleos, ≥ 8 GB de `deviceMemory`,
  `MediaRecorder` + `MediaSource` y viewport ≥ 1024×600; `medium` con ≥ 4
  núcleos, ≥ 4 GB y `MediaRecorder`. Si `deviceMemory` no existe se asumen 4 GB.
  Nunca se concede `extreme`.

Reglas destacadas de la matriz:

- **Web bloquea siempre 8K (4320p) y 120 fps** con motivo explícito.
- **En Web siempre advierten**: 1080p, 2K, 4K, 60 fps, MP3 320 kbps, MKV y MOV
  (y WebM si el navegador no reporta capacidades WebM).
- **Escritorio/móvil**: 720p advierte en `low`; 1080p requiere `medium` y
  advierte en `medium`; 2K/4K/8K y 120 fps requieren `high` y advierten salvo en
  `extreme`; 60 fps advierte en `medium`; MP3 320 advierte en `low`.
- La pantalla **Hardware** muestra el diagnóstico completo y todas las opciones
  con su estado (Habilitada / Advertencia / Bloqueada) y motivo.

Valores por defecto seguros: MP4, la mejor resolución habilitada sin advertencia
(1080p en perfiles altos IO; 720p en Web `high`; 480p en perfiles bajos),
30 fps y MP3 192 kbps.

## Alerta de renderizado en Web

Cuando la app corre en Web (`kIsWeb`) y la selección incluye opciones con
`requiresWarning`, se muestra `WebRenderQualityAlert` dentro de la tarjeta de
formato de salida:

1. Explica por qué la opción es pesada para el navegador (RAM/CPU compartidas
   con la pestaña, riesgo de lentitud o cuelgue).
2. Recomienda reducir resolución/fps, elegir MP4/WebM y MP3 ≤ 256 kbps, cerrar
   pestañas pesadas o usar escritorio/worker dedicado para 2K/4K/8K/120 fps.
3. Exige marcar «Entiendo los riesgos…» para habilitar «Iniciar tarea».
4. La confirmación se reinicia ante cualquier cambio de selección y después de
   iniciar cada tarea.

`WorkspaceController.startProcessing()` vuelve a validar la confirmación, de
modo que no se puede iniciar una tarea advertida sin aceptarla, ni siquiera
saltándose la UI. En escritorio/móvil se usa el mismo componente reutilizable
`RenderQualityAlert` con textos y recomendaciones propias.

## Estructura del proyecto

```
lib/
├── main.dart / app.dart
├── core/
│   ├── config/         # AppConfig (--dart-define)
│   ├── di/             # service_locator (get_it + AppDependencies)
│   ├── errors/         # describeError
│   ├── theme/          # Material 3 claro/oscuro
│   ├── utils/          # formatDuration
│   └── widgets/        # SectionCard, ResponsibleUseNotice
├── features/
│   ├── about/          # Acerca de (arquitectura, motores, responsables)
│   ├── hardware/       # diagnóstico, capacidades de hardware y códecs
│   ├── media/          # catálogo, matriz de calidad, motores, exportación
│   ├── settings/       # ajustes, motor, worker/Cobalt, dependencias
│   └── workspace/      # shell, URL/lote, tareas, exportación, hardware
└── platform/
    ├── clipboard/      # ClipboardGateway (+ IO / Web / stub)
    ├── downloads/      # DownloadGateway (+ IO / Web / stub)
    ├── notifications/  # NotificationGateway (+ Web / noop)
    ├── process/        # ProcessRunner (+ IO / stub)
    └── share/          # ShareGateway / ShareIntentGateway
test/
├── app_test.dart
├── domain/             # política de hardware, matriz, tareas, validador URL
├── helpers/            # dobles de prueba
├── infrastructure/     # backends demo/worker, hardware IO
└── presentation/       # controlador de pantalla principal
docs/
├── ARCHITECTURE.md     # capas, DI/Riverpod, importaciones condicionales, flujos
├── WORKER_PROTOCOL.md  # contrato REST del worker, CORS, seguridad, ejemplos
├── TESTING.md          # pruebas automatizadas, checklist manual y próximos pasos
├── RESPONSIBLE_USE.md  # aviso de uso responsable y límites legales
└── backend/            # Docker Compose, .env.example, esbozo de worker
```

La arquitectura detallada está en
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Pruebas

```bash
flutter pub get
flutter analyze
flutter test
flutter build web --release
```

- `flutter analyze`: sin incidencias.
- `flutter test`: pruebas de dominio, adaptadores, backends con `MockClient`,
  controlador de pantalla principal y widgets.
- `flutter build web --release`: compila correctamente (incluido el dry run de
  Wasm). La compilación de escritorio requiere el toolchain nativo instalado
  (por ejemplo, Visual Studio con «Desktop development with C++» en Windows).

La lista de pruebas y el checklist manual de verificación están en
[docs/TESTING.md](docs/TESTING.md).

## Ramas y contribución

- `main`: rama estable; solo recibe cambios verificados.
- `debug`: rama de desarrollo activa donde se trabaja mientras se programa.
- Los cambios se integran a `main` cuando están listos y verificados.
- No hay archivos de CI/CD (`.github/workflows`) porque el token de `gh` no
  tiene alcance `workflow`.

Repositorio público: <https://github.com/GoldenFenix92/Open-Mux>.

## Próximos pasos recomendados

1. Worker de referencia estable (contenedor reproducible con FFmpeg + yt-dlp,
   cola persistente, cancelación real y CORS) y publicación de una imagen de
   ejemplo.
2. Backend nativo de escritorio con `Process` (detección de FFmpeg/yt-dlp,
   progreso real y selección de carpeta de salida).
3. Adaptador móvil (worker remoto o plugin nativo) con descargas en segundo
   plano y gestión de batería/red.
4. Descarga directa de la salida desde la tarea completada y verificación de
   integridad (tamaño/checksum).
5. Autenticación opcional del worker y límites de cuota por usuario.
6. Internacionalización (español/inglés) y accesibilidad (semántica, atajos,
   escalado de texto).
7. CI multiplataforma (análisis, pruebas y compilación Web; escritorio/móvil
   cuando haya runners disponibles) y publicación del sitio Web.

## Licencia

MIT © 2026 Open Mux contributors. Consulta [LICENSE](LICENSE).