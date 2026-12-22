# Open Mux

**Open Mux** es una aplicación y sitio web open source (MIT) hecho con Flutter
para **inspeccionar enlaces, descargar y convertir contenido multimedia**:
exportación de video en varios contenedores, resoluciones y tasas de cuadros,
conversión a MP3 CBR a 128/192/256/320 kbps, análisis de capacidad del
hardware, matriz de calidades y una alerta específica de calidad de renderizado
en Web con confirmación consciente.

Es una herramienta técnica neutral: no incluye anuncios, rastreadores, marcas
comerciales de terceros ni funciones de monetización. Funciona en **Web,
Windows, macOS, Linux, Android e iOS** a partir del mismo código.

> **Estado del backend:** por defecto la app usa un **simulador local (demo)**
> que permite probar toda la interfaz, la matriz de calidades, la alerta Web y
> el ciclo de vida de tareas sin descargar ni transcodificar nada. El
> procesamiento real se delega en un **worker externo** configurable con
> `--dart-define=OPEN_MUX_WORKER_URL=...` (ver
> [docs/WORKER_PROTOCOL.md](docs/WORKER_PROTOCOL.md)). En Web el navegador no
> puede ejecutar FFmpeg/yt-dlp; por eso el worker es obligatorio para procesar
> contenido real en el navegador.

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
- **Exportación de video**: contenedores MP4, WebM, MKV y MOV; resoluciones
  360p, 480p, 720p, 1080p, 1440p (2K), 2160p (4K) y 4320p (8K); tasas de 30,
  60 y 120 fps.
- **Conversión a MP3**: 128, 192, 256 y 320 kbps CBR.
- **Análisis de hardware** (`HardwareCapabilityService`) con adaptadores por
  entorno:
  - Escritorio/móvil: núcleos de CPU, RAM total y disponible, SO y arquitectura
    → nivel `low` / `medium` / `high` / `extreme`.
  - Web: señales conservadoras del navegador (`hardwareConcurrency`,
    `deviceMemory` si existe, viewport/DPR y capacidades
    `MediaRecorder`/`MediaSource`/`HTMLVideo`) → máximo `high`.
- **Matriz de calidad**: cada opción expone `enabled`, `requiresWarning` y
  `reason`; las opciones bloqueadas nunca llevan advertencia.
- **Alerta de calidad de renderizado en Web**: componente reutilizable
  (`WebRenderQualityAlert` / `RenderQualityAlert`) que explica los riesgos,
  sugiere reducir resolución/fps, elegir un perfil más ligero o usar
  escritorio/worker dedicado, y exige marcar una casilla antes de iniciar.
- **Tareas**: estados `queued`, `analyzing`, `processing`, `completed`,
  `failed`, `cancelled`; progreso porcentual, mensaje de estado, cancelación,
  errores legibles, resultado y limpieza de tareas terminadas.
- **Interfaz responsive/adaptive** en español: barra lateral en escritorio/Web
  (≥ 900 px), navegación inferior en móvil, dos columnas en pantallas anchas
  (≥ 1180 px), tema claro/oscuro del sistema.

## Inicio rápido

Requisitos: Flutter 3.41+ (Dart 3.11+, restricción `sdk: ^3.11.3`). Para Web,
Chrome/Chromium; para escritorio/móvil, el toolchain habitual de cada plataforma
(Visual Studio en Windows, Xcode en macOS/iOS, Android SDK, etc.).

```bash
git clone https://github.com/GoldenFenix92/Open-Mux.git
cd Open-Mux
git checkout debug        # rama de desarrollo; main es la rama estable
flutter pub get
```

### Web

```bash
flutter run -d chrome
# Con worker real:
flutter run -d chrome --dart-define=OPEN_MUX_WORKER_URL=https://worker.example.com/api
# Compilación de producción:
flutter build web --release
```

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
plataforma destino (por ejemplo `flutter build web --dart-define=...`).

> **Nota Android:** si Gradle falla por incompatibilidad con la versión de Java
> instalada, usa un JDK 17–24 (por ejemplo, configurando `org.gradle.java.home`)
> o actualiza el Gradle wrapper del proyecto a una versión compatible.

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
  núcleos, ≥ 4 GB y `MediaRecorder`; si `deviceMemory` no existe se asumen 4 GB.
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

## Procesamiento real: worker externo

El contrato de dominio es `MediaProcessingBackend` (`inspect`, `process`,
`cancel`, `dispose`). Existen dos implementaciones:

- `DemoMediaProcessingBackend`: simulador local por defecto (marcado como
  «Demo» en la interfaz; salida `demo://resultados/...`).
- `HttpWorkerMediaProcessingBackend`: cliente REST para un worker externo
  (`POST v1/inspect`, `POST v1/jobs`, `GET v1/jobs/{id}` con polling,
  `DELETE v1/jobs/{id}` para cancelar).

El contrato HTTP completo, CORS, manejo de errores, seguridad/SSRF y un esbozo
de worker con FFmpeg/yt-dlp están en
[docs/WORKER_PROTOCOL.md](docs/WORKER_PROTOCOL.md).

### Cómo se conecta la extracción/transcodificación

- **Web**: el navegador no ejecuta binarios nativos ni elude CORS. La UI valida
  y configura la tarea; el worker externo inspecciona, descarga y transcodifica
  y devuelve progreso y una URL de salida. Sin worker configurado, Web usa el
  modo demo.
- **Escritorio**: el adaptador IO de hardware ya funciona de forma nativa. El
  siguiente paso es un backend nativo que invoque FFmpeg/yt-dlp con
  `Process.start` y traduzca su salida a eventos de progreso (mismo contrato).
- **Móvil**: el adaptador IO clasifica CPU/RAM. Para procesar en el dispositivo
  se puede usar un worker remoto o canales/plugins nativos con FFmpeg y
  descargas en segundo plano, respetando batería, red y políticas de la tienda.

## Estructura del proyecto

```
lib/
├── main.dart / app.dart
├── core/                 # AppConfig, describeError, formatDuration
├── domain/               # entidades, errores, contratos y servicios puros
├── infrastructure/
│   ├── hardware/         # adaptadores Web (package:web) e IO (dart:io + system_info2)
│   └── media/            # backend demo, cliente HTTP de worker y factoría
└── presentation/
    ├── state/            # WorkspaceController (ChangeNotifier)
    ├── theme/            # Material 3 claro/oscuro
    ├── screens/          # shell responsive, Trabajo, Hardware, Acerca de
    └── widgets/          # tarjetas, alerta Web reutilizable, tareas, matriz…
test/                     # pruebas unitarias, de widget y de integración de backend
docs/
├── ARCHITECTURE.md       # capas, importaciones condicionales, umbrales, flujos
├── WORKER_PROTOCOL.md    # contrato REST del worker, CORS, seguridad, ejemplos
├── TESTING.md            # pruebas automatizadas, checklist manual y próximos pasos
└── RESPONSIBLE_USE.md    # aviso de uso responsable y límites legales
```

La arquitectura detallada (incluidas importaciones condicionales, reglas de la
matriz y ciclo de vida de tareas) está en
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Pruebas

```bash
flutter analyze
flutter test
flutter build web --release
```

- `flutter analyze`: sin incidencias.
- `flutter test`: 76 pruebas (dominio, adaptadores, backends con `MockClient`,
  controlador y widgets responsive/alerta Web).
- `flutter build web --release`: compila correctamente (incluido el dry run de
  Wasm). La compilación de escritorio requiere el toolchain nativo instalado
  (por ejemplo, Visual Studio con «Desktop development with C++» en Windows).

La lista de pruebas y el checklist manual de verificación están en
[docs/TESTING.md](docs/TESTING.md).

## Ramas y contribución

- `main`: rama estable; solo recibe cambios verificados.
- `debug`: rama de desarrollo activa donde se trabaja mientras se programa.
- Los cambios se integran a `main` cuando están listos y verificados.

Repositorio público: <https://github.com/GoldenFenix92/Open-Mux>.

## Próximos pasos recomendados

1. Implementar el worker de referencia (contenedor reproducible con FFmpeg +
   yt-dlp, cola, cancelación real y CORS) y publicar una imagen de ejemplo.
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
