"""Esbozo del worker HTTP de referencia para Open Mux.

Implementa el protocolo REST de docs/WORKER_PROTOCOL.md:
- POST /v1/inspect  -> metadatos (yt-dlp --dump-single-json)
- POST /v1/jobs     -> crea trabajo y lo encola (en memoria)
- GET  /v1/jobs/{id}-> estado y progreso (polling)
- DELETE /v1/jobs/{id}-> cancelación best-effort

NOTA: es un esbozo orientativo, no una implementación lista para producción.
El operador del backend debe añadir autenticación, límites, CORS, SSRF y
persistencia según su despliegue.
"""

from __future__ import annotations

import json
import os
import subprocess
import threading
import uuid
from dataclasses import dataclass, field
from typing import Any, Dict, Optional

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse

app = FastAPI(title="Open Mux Worker (esbozo)", version="0.1.0")

WORKER_TOKEN = os.environ.get("WORKER_TOKEN", "")
CORS_ORIGIN = os.environ.get("CORS_ORIGIN", "*")
MAX_DURATION_SECONDS = int(os.environ.get("MAX_DURATION_SECONDS", "3600"))
MAX_FILE_SIZE_MB = int(os.environ.get("MAX_FILE_SIZE_MB", "2000"))

# jobs: job_id -> estado
jobs: Dict[str, Dict[str, Any]] = {}
jobs_lock = threading.Lock()


def _cors_headers() -> Dict[str, str]:
    return {
        "Access-Control-Allow-Origin": CORS_ORIGIN,
        "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Accept, Authorization",
        "Access-Control-Max-Age": "600",
    }


def _check_auth(request: Request) -> None:
    if WORKER_TOKEN:
        auth = request.headers.get("authorization", "")
        expected = f"Bearer {WORKER_TOKEN}"
        if auth != expected:
            raise HTTPException(status_code=401, detail="Token inválido o faltante")


@app.options("/{full_path:path}")
async def preflight(full_path: str):
    return JSONResponse(content={}, headers=_cors_headers(), status_code=204)


@app.get("/v1/health")
async def health():
    return JSONResponse(
        content={"status": "ok", "service": "openmux-worker"},
        headers=_cors_headers(),
    )


@app.post("/v1/inspect")
async def inspect(request: Request):
    _check_auth(request)
    body = await request.json()
    url = body.get("url", "").strip()
    if not url:
        raise HTTPException(status_code=400, detail="Falta la URL")
    try:
        result = subprocess.run(
            ["yt-dlp", "--dump-single-json", "--no-playlist", "--skip-download", "--no-warnings", url],
            capture_output=True, text=True, timeout=90,
        )
        if result.returncode != 0:
            raise HTTPException(status_code=422, detail=f"yt-dlp falló: {result.stderr.strip()}")
        data = json.loads(result.stdout)
        return JSONResponse(
            content={
                "title": data.get("title", "Contenido sin título"),
                "author": data.get("uploader") or data.get("channel"),
                "source_url": data.get("webpage_url", url),
                "duration_seconds": data.get("duration"),
                "thumbnail_url": data.get("thumbnail"),
                "platform": data.get("extractor_key", "generic"),
                "formats": [],
            },
            headers=_cors_headers(),
        )
    except subprocess.TimeoutExpired:
        raise HTTPException(status_code=504, detail="Tiempo de espera agotado inspeccionando")


@dataclass
class Job:
    job_id: str
    task_id: str
    status: str = "queued"
    progress: float = 0.0
    message: str = "En cola"
    output_url: Optional[str] = None
    error: Optional[str] = None


@app.post("/v1/jobs")
async def create_job(request: Request):
    _check_auth(request)
    body = await request.json()
    task_id = body.get("task_id") or str(uuid.uuid4())
    job_id = str(uuid.uuid4())
    job = Job(job_id=job_id, task_id=task_id)
    with jobs_lock:
        jobs[job_id] = {
            "job_id": job.job_id,
            "task_id": job.task_id,
            "status": job.status,
            "progress": job.progress,
            "message": job.message,
        }
    # Aquí se lanzaría el procesamiento en segundo plano (yt-dlp + FFmpeg).
    # Este esbozo solo registra el trabajo y deja el estado en 'queued'.
    return JSONResponse(
        content={
            "job_id": job.job_id,
            "status": "queued",
            "progress": 0.0,
            "message": "En cola",
        },
        headers=_cors_headers(),
    )


@app.get("/v1/jobs/{job_id}")
async def get_job(job_id: str, request: Request):
    _check_auth(request)
    with jobs_lock:
        job = jobs.get(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Trabajo no encontrado")
    return JSONResponse(content=job, headers=_cors_headers())


@app.delete("/v1/jobs/{job_id}")
async def delete_job(job_id: str, request: Request):
    _check_auth(request)
    with jobs_lock:
        jobs.pop(job_id, None)
    return JSONResponse(content={}, headers=_cors_headers(), status_code=204)
