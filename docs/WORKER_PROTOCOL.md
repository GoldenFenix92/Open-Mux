# Protocolo del worker multimedia

`HttpWorkerMediaProcessingBackend` habla con un worker HTTP externo que realiza
la inspección, extracción/descarga y transcodificación reales (por ejemplo con
`yt-dlp` y `ffmpeg`). Open Mux no incluye binarios nativos ni aloja contenido.

## Configuración

```bash
flutter run -d chrome --dart-define=OPEN_MUX_WORKER_URL=https://worker.example.com/api
```

- La URL debe ser `http(s)` con host; si no, la app usa el simulador demo.
- Se normaliza con una barra final: `https://host/api` → `https://host/api/`.
  Los endpoints se resuelven de forma relativa, por lo que un prefijo de ruta
  como `/api` se conserva.
- No incluyas query string ni fragmento en la URL base.

## Resumen de endpoints

| Método | Ruta | Uso |
|---|---|---|
| `POST` | `v1/inspect` | Obtener metadatos del enlace |
| `POST` | `v1/jobs` | Crear un trabajo de exportación |
| `GET` | `v1/jobs/{job_id}` | Consultar estado y progreso (polling ~900 ms) |
| `DELETE` | `v1/jobs/{job_id}` | Cancelar un trabajo (best-effort) |
| `GET` (opcional) | `v1/jobs/{job_id}/events` | WebSocket de progreso en tiempo real |

Todas las peticiones envían `Accept: application/json` y `Content-Type:
application/json`; el cliente aplica un timeout de 30 s por petición.

## POST v1/inspect

Solicitud:

```json
{ "url": "https://example.org/contenido" }
```

Respuesta `2xx`:

```json
{
  "title": "Título del contenido",
  "author": "Autor o canal",
  "source_url": "https://example.org/contenido",
  "duration_seconds": 215.5,
  "thumbnail_url": "https://img.example.org/thumb.jpg",
  "platform": "generic",
  "formats": [
    {
      "id": "video-1080",
      "label": "Video 1080p",
      "extension": "mp4",
      "kind": "video",
      "width": 1920,
      "height": 1080,
      "fps": 30,
      "bitrate_kbps": 4500,
      "file_size_bytes": 121000000,
      "url": "https://cdn.example.org/video.mp4"
    },
    {
      "id": "audio-m4a",
      "label": "Audio original",
      "extension": "m4a",
      "kind": "audio",
      "bitrate_kbps": 128
    }
  ]
}
```

Notas de parseo (`MediaMetadata.fromJson`):

- `title` ausente o vacío → `"Contenido sin título"`.
- `duration_seconds` (número ≥ 0) o `duration_ms` (entero ≥ 0) son opcionales.
- `formats` es una lista de objetos; `kind: "audio"` (o `audio_only: true`)
  marca formatos solo de audio. Los campos numéricos aceptan enteros o cadenas
  numéricas y se redondean.
- Los campos desconocidos se ignoran; los campos vacíos se normalizan a `null`.

## POST v1/jobs

Solicitud (cuerpo de `ProcessingRequest.toJson()`):

```json
{
  "task_id": "task-1730000000000000-1",
  "url": "https://example.org/contenido",
  "title": "Título del contenido",
  "output_filename": "titulo_del_contenido_1080p_30fps.mp4",
  "export": {
    "kind": "video",
    "container": "mp4",
    "resolution": "1080p",
    "width": 1920,
    "height": 1080,
    "fps": 30
  }
}
```

Para MP3:

```json
{
  "task_id": "task-1730000000000000-2",
  "url": "https://example.org/contenido",
  "title": "Título del contenido",
  "output_filename": "titulo_del_contenido_192kbps.mp3",
  "export": {
    "kind": "audio_mp3",
    "format": "mp3",
    "bitrate_kbps": 192
  }
}
```

Valores de `export`:

- `kind`: `"video"` o `"audio_mp3"`.
- `container`: `"mp4"`, `"webm"`, `"mkv"` o `"mov"`.
- `resolution`: `"360p"`, `"480p"`, `"720p"`, `"1080p"`, `"1440p"`, `"2160p"`
  o `"4320p"`, con `width`/`height` coherentes (640×360, 854×480, 1280×720,
  1920×1080, 2560×1440, 3840×2160, 7680×4320).
- `fps`: `30`, `60` o `120`.
- `bitrate_kbps`: `128`, `192`, `256` o `320`.
- `output_filename` es el nombre sugerido ya saneado (sin acentos ni caracteres
  problemáticos); el worker puede ignorarlo o usarlo como referencia.

Respuesta `2xx`:

```json
{ "job_id": "job-abc123", "status": "queued", "progress": 0.0, "message": "En cola" }
```

`job_id` es obligatorio (`id` se acepta como alias). El cliente emite un evento
`analyzing` inicial con `progress` (0.02 por defecto) y el `message` recibido.

## GET v1/jobs/{job_id}

El cliente hace polling cada ~900 ms hasta recibir un estado terminal:

```json
{
  "status": "processing",
  "progress": 0.65,
  "message": "Codificando a MP4 1080p30…"
}
```

| `status` recibido | Evento en la app | Estado de la tarea |
|---|---|---|
| `queued` | progreso | `analyzing` |
| `analyzing` | progreso | `analyzing` |
| `processing` | progreso | `processing` |
| `completed`, `done`, `finished` | `ProcessingCompleted` | `completed` |
| `failed`, `error` | `ProcessingFailed` | `failed` |
| `cancelled`, `canceled` | `ProcessingCancelled` | `cancelled` |
| cualquier otro | progreso con `"Estado del worker: …"` | conserva el actual |

- `progress` es un número entre `0.0` y `1.0` (se recorta a ese rango).
- `message` es texto opcional; si falta se usa un mensaje genérico en español.
- En estado terminal completado, `output_url` (o `output_location`) puede ser una
  URL absoluta o relativa a la base; si falta se usa `worker://jobs/{job_id}`.
- En `failed`, el mensaje de error se toma de `error` (cadena u objeto con
  `message`), `message` o un texto por defecto.

## DELETE v1/jobs/{job_id}

Se invoca al cancelar una tarea activa tras crear el trabajo. Respuesta esperada
`2xx` (por ejemplo `204 No Content`); cualquier error se ignora porque la tarea
ya quedó cancelada localmente. El cliente deja de hacer polling al cancelar.

## Errores HTTP y JSON

- Cualquier código fuera de `200–299` se considera error. En inspección lanza
  `BackendException`; en procesamiento emite `ProcessingFailed` con
  `code: "http_<status>"`.
- Mensaje de error: se busca en el cuerpo JSON en `error` (cadena u objeto con
  `message`), `message` o `detail`; si el cuerpo es texto plano no vacío se usa
  tal cual; en último caso `"El worker respondió con HTTP <status>."`.
- Un `2xx` con JSON inválido en inspección produce `BackendException`; en
  procesamiento, `ProcessingFailed`.
- Un fallo de red o timeout se convierte en `ProcessingFailed` / excepción con
  mensaje legible (`describeError`).

## CORS (obligatorio para Web)

El navegador exige que el worker responda a preflight `OPTIONS` y permita el
origen de la app:

```http
Access-Control-Allow-Origin: https://tu-app.example
Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS
Access-Control-Allow-Headers: Content-Type, Accept, Authorization
Access-Control-Max-Age: 600
```

Responde `204` a `OPTIONS` sin exigir cuerpo. Si la app se sirve desde otro
origen, no uses `*` junto con credenciales; prefiere una lista explícita.

## Seguridad y uso responsable

El worker es la frontera de confianza; la validación sintáctica del cliente
(`UrlValidator`) no sustituye estas medidas:

1. Acepta solo `http`/`https` y rechaza credenciales incrustadas, esquemas
   `file:`, `data:`, etc.
2. Aplica una lista de hosts/plataformas permitidos o una política explícita
   según tu despliegue. No lo expongas como proxy abierto.
3. Bloquea SSRF: resuelve DNS y rechaza IPs privadas, loopback, link-local y
   metadatos cloud (incluido `169.254.169.254`), también en redirecciones.
4. Limita tamaño, duración, tiempo de ejecución, concurrencia y espacio en
   disco; usa contenedores sin privilegios y borra archivos temporales.
5. No implementes elusión de DRM ni de medidas tecnológicas de protección.
   Procesa únicamente contenido propio, de dominio público o autorizado, y
   respeta los derechos de autor y los términos de cada plataforma.
6. Si añades autenticación (token Bearer o clave de API), valídala en cada
   endpoint y documéntala; el cliente actual no envía credenciales.

### Autenticación de Cobalt

Open Mux envía la cabecera `Authorization: Api-Key <token>` en cada petición a
una instancia autohospedada de Cobalt (configurada en Ajustes > Cobalt
autohospedado). Valida esa clave en cada endpoint de Cobalt y documenta los
códigos de error de autenticación. Cobalt no expone metadatos nativos, por lo
que Open Mux los sintetiza desde la URL.

### WebSocket de progreso (opcional)

Si el backend expone `GET v1/jobs/{job_id}/events` como WebSocket, puede empujar
eventos de progreso en tiempo real en lugar de (o además de) el polling HTTP.
Mensaje sugerido:

```json
{ "job_id": "job-abc123", "status": "processing", "progress": 0.65, "message": "Codificando…" }
```

Open Mux usa polling HTTP por defecto; el WebSocket es una mejora opcional del
backend y no es necesaria para que la app funcione.

## Esbozo de implementación

Un worker típico (Node/Express, FastAPI, Go, etc.) necesita:

- Un mapa en memoria o cola persistente `job_id → { task_id, estado,
  progreso, mensaje, output_url, error }`.
- `POST v1/inspect`: ejecutar extracción de metadatos (por ejemplo `yt-dlp
  --dump-single-json --skip-download <url>`) y mapear el resultado al JSON de
  inspección.
- `POST v1/jobs`: validar el cuerpo, crear el `job_id`, responder de inmediato
  y procesar en segundo plano:
  - Video MP4 H.264/AAC (ejemplo orientativo):
    `ffmpeg -i entrada -vf scale=-2:1080 -r 30 -c:v libx264 -preset medium -crf 20 -c:a aac -b:a 160k -movflags +faststart salida.mp4`
    (WebM: `libvpx-vp9` + `libopus`; MKV/MOV cambian el contenedor/códecs).
  - MP3 CBR: `ffmpeg -i entrada -vn -c:a libmp3lame -b:a 192k salida.mp3`.
  - Actualizar `progress` leyendo la salida de `ffmpeg -progress pipe:1`
    (mapear `out_time_ms` respecto a la duración total).
- `GET v1/jobs/{id}`: devolver estado/progreso/mensaje y `output_url` si terminó.
- `DELETE v1/jobs/{id}`: matar el proceso hijo si sigue activo y marcar
  `cancelled`.
- Publicar la salida con expiración (URL firmada, almacenamiento temporal) o
  servirla desde el propio worker.

## Prueba manual con curl

```bash
curl -s -X POST https://worker.example.com/api/v1/inspect \
  -H "Content-Type: application/json" -H "Accept: application/json" \
  -d '{"url":"https://example.org/contenido"}'

curl -s -X POST https://worker.example.com/api/v1/jobs \
  -H "Content-Type: application/json" -H "Accept: application/json" \
  -d '{"task_id":"t1","url":"https://example.org/contenido","title":"Demo","output_filename":"demo.mp3","export":{"kind":"audio_mp3","format":"mp3","bitrate_kbps":192}}'

curl -s https://worker.example.com/api/v1/jobs/job-abc123
curl -s -X DELETE -o /dev/null -w "%{http_code}\n" \
  https://worker.example.com/api/v1/jobs/job-abc123
```

Las pruebas automatizadas del cliente usan `MockClient` de `package:http/testing.dart`
(ver `test/infrastructure/http_worker_media_processing_backend_test.dart`).
