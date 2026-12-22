# Directorio `backend/`

Este directorio contiene la **especificación de referencia** de un backend autohospedado
para Open Mux (worker HTTP + opción de Cobalt). **Open Mux no incluye binarios nativos
(FFmpeg, yt-dlp) ni aloja contenido de terceros.** El backend es opcional: la app
funciona en modo demostración sin él.

```
backend/
├── docker-compose.yml      # Orquestación: worker + (opcional) cobalt
├── worker/                 # Esbozo del worker HTTP (FastAPI / Node / Go)
│   ├── Dockerfile
│   └── requirements.txt
├── cobalt/
│   └── README.md           # Nota sobre la instancia autohospedada de Cobalt
├── .env.example            # Variables de entorno del backend
└── README.md               # Esta guía
```

## Arquitectura del backend

```
                    ┌──────────────┐
     Flutter (Web)  │   Worker     │   FFmpeg + yt-dlp + FFprobe
     -------------►│   HTTP API   │───────────────────────┐
                    └──────────────┘                     │
                                     ┌──────────────┴─────┐
                                     ▼                    ▼
                                (temporales)          (salida)
                                    disco             archivos
```

## Puesta en marcha rápida

```bash
cd backend
cp .env.example .env
# Edita .env con tus valores (WORKER_TOKEN, CORS_ORIGIN, etc.)
docker compose up --build
```

El worker escucha en `http://localhost:8000`. Desde Open Mux, configura:

- **Web:** `flutter run -d web-server --web-port 5123 --web-hostname localhost --dart-define=OPEN_MUX_WORKER_URL=http://localhost:8000/api` (desde el mismo equipo usa `http://host.docker.internal:8000/api` si el navegador no resuelve `localhost` dentro del contenedor).
- **Escritorio:** igual, con la URL que alcance el contenedor.

## Endpoints REST

| Método | Ruta | Descripción |
|--------|------|-------------|
| `GET` | `/v1/health` | Estado del servicio (200 si está vivo) |
| `POST` | `/v1/inspect` | Metadatos del enlace (`{ "url": "..." }`) |
| `POST` | `/v1/jobs` | Crear trabajo de exportación (cuerpo `ProcessingRequest`) |
| `GET` | `/v1/jobs/{job_id}` | Consultar estado/progreso (polling ~900 ms) |
| `DELETE` | `/v1/jobs/{job_id}` | Cancelar trabajo (best-effort) |
| `OPTIONS` | `/v1/*` | Preflight CORS (obligatorio para Web) |

Todas las respuestas son `application/json`. El cliente de Open Mux envía
`Accept: application/json` y `Content-Type: application/json`.

### POST /v1/inspect

**Solicitud:**
```json
{ "url": "https://example.org/contenido" }
```

**Respuesta 2xx:**
```json
{
  "title": "Título del contenido",
  "author": "Autor o canal",
  "source_url": "https://example.org/contenido",
  "duration_seconds": 215.5,
  "thumbnail_url": "https://img.example.org/thumb.jpg",
  "platform": "generic",
  "formats": []
}
```

### POST /v1/jobs

**Solicitud** (cuerpo de `ProcessingRequest.toJson()`):
```json
{
  "task_id": "task-123",
  "url": "https://example.org/contenido",
  "title": "Título",
  "output_filename": "titulo_1080p_30fps.mp4",
  "export": {
    "kind": "video",
    "container": "mp4",
    "video_codec": "h264",
    "resolution": "1080p",
    "width": 1920,
    "height": 1080,
    "fps": 30
  }
}
```

**Respuesta 2xx:**
```json
{ "job_id": "job-abc123", "status": "queued", "progress": 0.0, "message": "En cola" }
```

### GET /v1/jobs/{job_id}

Devuelve `status`, `progress` (0.0–1.0), `message` y, al completar, `output_url`.
Estados terminales: `completed`, `failed`, `error`, `cancelled`, `canceled`.

### DELETE /v1/jobs/{job_id}

Cancela el trabajo. Se ignora cualquier error de respuesta.

### WebSocket (opcional) `/v1/jobs/{job_id}/events`

Si se implementa, el servidor puede empujar eventos de progreso en tiempo real
en lugar de (o además de) el polling HTTP. Mensaje sugerido:

```json
{ "job_id": "job-abc123", "status": "processing", "progress": 0.65, "message": "Codificando…" }
```

Open Mux usa polling por defecto; el WebSocket es una mejora opcional del backend.

## Autenticación y CORS

- `WORKER_TOKEN`: si se define, el worker lo valida en cada petición mediante la
  cabecera `Authorization: Bearer <token>`. Open Mux envía el token configurado
  en Ajustes > Worker HTTP autohospedado.
- CORS obligatorio para la app en Web:

```http
Access-Control-Allow-Origin: https://tu-origen-de-la-app
Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS
Access-Control-Allow-Headers: Content-Type, Accept, Authorization
Access-Control-Max-Age: 600
```

Responde `204` a `OPTIONS` sin cuerpo. No uses `*` junto con credenciales.

## Seguridad (responsabilidad del operador del backend)

1. Acepta solo esquemas `http`/`https`; rechaza `file:`, `data:`, credenciales
   incrustadas y hosts no permitidos.
2. Bloquea SSRF: rechaza IPs privadas, loopback, link-local y metadatos cloud
   (incluido `169.254.169.254`), también en redirecciones.
3. Limita tamaño, duración, tiempo de ejecución, concurrencia y espacio en disco.
4. Ejecuta en contenedores sin privilegios y borra archivos temporales.
5. No eludas DRM ni medidas tecnológicas de protección. Procesa solo contenido
   propio, de dominio público o autorizado, respetando derechos de autor y
   términos de cada plataforma.

## Cobalt (opcional)

Open Mux también soporta una instancia autohospedada de Cobalt como pasarela de
descarga. **Cobalt no expone metadatos nativos**, por lo que Open Mux sintetiza
metadatos mínimos a partir de la URL. Para descargas por lotes o conversión a
MP3/AV1 se recomienda el worker o el motor local.

Configura en Ajustes > Cobalt autohospedado (URL base + Api-Key opcional).

---

> **Uso responsable:** Open Mux es una herramienta técnica neutral. Tú eres
> responsable del contenido que proceses. Respeta derechos de autor y los
> términos de uso de cada plataforma.