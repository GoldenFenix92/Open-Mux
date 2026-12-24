# Esbozo del worker HTTP de referencia para Open Mux.
#
# Este worker implementa el protocolo REST definido en docs/WORKER_PROTOCOL.md
# y realiza la extracción/descarga real con yt-dlp y transcodificación con FFmpeg.
# Es un esbozo orientativo: el operador del backend es responsable de su
# seguridad, límites y cumplimiento legal.

FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    DEBIAN_FRONTEND=noninteractive

# Dependencias del sistema: FFmpeg, yt-dlp, curl (healthcheck).
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg \
        ca-certificates \
        curl \
    && rm -rf /var/lib/apt/lists/*

# yt-dlp desde el repositorio oficial (pip) para tener una versión reciente.
RUN pip install --no-cache-dir --upgrade yt-dlp

# FastAPI + uvicorn para la API REST.
RUN pip install --no-cache-dir fastapi uvicorn python-multipart

WORKDIR /app
COPY worker/ ./worker

EXPOSE 8000

CMD ["uvicorn", "worker.main:app", "--host", "0.0.0.0", "--port", "8000"]
