# Cobalt (opcional)

Open Mux soporta una instancia autohospedada de [Cobalt](https://github.com/arl/cobalt)
como pasarela de descarga alternativa al worker HTTP.

## Limitación documentada

Cobalt **no expone un endpoint nativo de metadatos**. Open Mux sintetiza metadatos
mínimos a partir de la URL (título provisional, plataforma = host). Para
descargas por lotes o conversión a MP3/AV1 se recomienda el worker o el motor
local (yt-dlp + FFmpeg).

## Autenticación

Open Mux envía la cabecera `Authorization: Api-Key <token>` en cada petición a
Cobalt. Configura la URL base y la Api-Key en Ajustes > Cobalt autohospedado.

## Despliegue

El `docker-compose.yml` de este directorio incluye un servicio `cobalt`
opcional basado en `ghcr.io/arl/cobalt:latest`. Descoméntalo y configura
`COBALT_API_KEY` en `.env` si lo usas.
