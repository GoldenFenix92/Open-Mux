"""Worker HTTP funcional para Open Mux (estilo y2mate con yt-dlp + FFmpeg).

Implementa el protocolo REST de docs/WORKER_PROTOCOL.md:
- GET  /v1/health                 -> estado del servicio
- POST /v1/inspect                -> metadatos y formatos (yt-dlp --dump-single-json)
- POST /v1/jobs                   -> crea trabajo y ejecuta descarga/conversión real
- GET  /v1/jobs/{id}              -> estado y progreso (polling)
- GET  /v1/files/{id}/{filename}  -> descarga directa del archivo generado
- DELETE /v1/jobs/{id}            -> cancelación del proceso activo
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
import threading
import uuid
from pathlib import Path
from typing import Any, Dict, Optional
from urllib.parse import quote, urlparse

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, JSONResponse

app = FastAPI(title="Open Mux Worker", version="1.0.0")

WORKER_TOKEN = os.environ.get("WORKER_TOKEN", "")
CORS_ORIGIN = os.environ.get("CORS_ORIGIN", "*")
MAX_DURATION_SECONDS = int(os.environ.get("MAX_DURATION_SECONDS", "3600"))
MAX_FILE_SIZE_MB = int(os.environ.get("MAX_FILE_SIZE_MB", "2000"))
JOBS_ROOT = Path(os.environ.get("OPENMUX_JOBS_DIR", Path(tempfile.gettempdir()) / "openmux_jobs"))
JOBS_ROOT.mkdir(parents=True, exist_ok=True)

# jobs: job_id -> estado
jobs: Dict[str, Dict[str, Any]] = {}
processes: Dict[str, subprocess.Popen[str]] = {}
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


def _validate_http_url(url: str) -> str:
    trimmed = url.strip()
    parsed = urlparse(trimmed)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        raise HTTPException(status_code=400, detail="URL http(s) inválida")
    return trimmed


def _safe_filename(name: str, fallback: str) -> str:
    cleaned = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "_", (name or "").strip())
    return cleaned or fallback


def _update_job(job_id: str, **fields: Any) -> None:
    with jobs_lock:
        if job_id in jobs:
            jobs[job_id].update(fields)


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
    url = _validate_http_url(body.get("url", ""))
    try:
        result = subprocess.run(
            [
                "yt-dlp",
                "--dump-single-json",
                "--no-playlist",
                "--skip-download",
                "--no-warnings",
                url,
            ],
            capture_output=True,
            text=True,
            timeout=90,
        )
        if result.returncode != 0:
            raise HTTPException(
                status_code=422,
                detail=f"yt-dlp falló: {result.stderr.strip() or 'error desconocido'}",
            )
        data = json.loads(result.stdout)
        formats = []
        for fmt in data.get("formats") or []:
            if not isinstance(fmt, dict):
                continue
            fmt_id = fmt.get("format_id")
            if not fmt_id:
                continue
            vcodec = fmt.get("vcodec") or "none"
            acodec = fmt.get("acodec") or "none"
            if vcodec == "none" and acodec == "none":
                continue
            formats.append(
                {
                    "id": str(fmt_id),
                    "label": fmt.get("format_note")
                    or fmt.get("resolution")
                    or str(fmt_id),
                    "ext": fmt.get("ext") or "mp4",
                    "height": fmt.get("height"),
                    "fps": fmt.get("fps"),
                    "audio_only": vcodec == "none",
                }
            )
        return JSONResponse(
            content={
                "title": data.get("title", "Contenido sin título"),
                "author": data.get("uploader") or data.get("channel"),
                "source_url": data.get("webpage_url", url),
                "duration_seconds": data.get("duration"),
                "thumbnail_url": data.get("thumbnail"),
                "platform": data.get("extractor_key", "generic"),
                "formats": formats[:20],
            },
            headers=_cors_headers(),
        )
    except subprocess.TimeoutExpired:
        raise HTTPException(
            status_code=504,
            detail="Tiempo de espera agotado inspeccionando",
        )


def _run_job(job_id: str, url: str, body: Dict[str, Any]) -> None:
    job_dir = JOBS_ROOT / job_id
    job_dir.mkdir(parents=True, exist_ok=True)
    export = body.get("export") if isinstance(body.get("export"), dict) else {}
    kind = str(export.get("kind") or "video").lower()
    container = str(export.get("container") or ("mp3" if kind == "audio" else "mp4")).lower()
    height = export.get("height")
    fps = export.get("fps")
    audio_format = str(export.get("format") or container or "mp3").lower()
    bitrate_kbps = export.get("bitrate_kbps") or 192
    requested_name = _safe_filename(
        str(body.get("output_filename") or ""),
        f"openmux_{job_id}.{audio_format if kind == 'audio' else container}",
    )
    stem = Path(requested_name).stem or f"openmux_{job_id}"
    output_template = str(job_dir / f"{stem}.%(ext)s")

    _update_job(
        job_id,
        status="analyzing",
        progress=0.08,
        message="Preparando descarga con yt-dlp…",
    )

    cmd = [
        "yt-dlp",
        "--no-playlist",
        "--newline",
        "--no-warnings",
        "--max-filesize",
        f"{MAX_FILE_SIZE_MB}M",
        "--progress-template",
        "download:OPENMUX_PCT:%(progress._percent_str)s",
        "-o",
        output_template,
    ]

    if kind == "audio":
        cmd.extend([
            "-x",
            "--audio-format",
            audio_format,
            "--audio-quality",
            f"{bitrate_kbps}K",
        ])
    else:
        if isinstance(height, int) and height > 0:
            if isinstance(fps, int) and fps > 0:
                fmt = (
                    f"bestvideo[height<={height}][fps<={fps}]+bestaudio/"
                    f"bestvideo[height<={height}]+bestaudio/best[height<={height}]/best"
                )
            else:
                fmt = (
                    f"bestvideo[height<={height}]+bestaudio/"
                    f"best[height<={height}]/best"
                )
        else:
            fmt = "bestvideo+bestaudio/best"
        cmd.extend(["-f", fmt, "--merge-output-format", container])

    cmd.append(url)

    try:
        proc = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            bufsize=1,
        )
        with jobs_lock:
            processes[job_id] = proc

        assert proc.stdout is not None
        last_lines: list[str] = []
        for raw_line in proc.stdout:
            line = raw_line.strip()
            if not line:
                continue
            with jobs_lock:
                if jobs.get(job_id, {}).get("status") == "cancelled":
                    proc.terminate()
                    return
            if line.startswith("OPENMUX_PCT:"):
                pct_str = line.split(":", 1)[1].strip().rstrip("%")
                try:
                    pct = max(0.0, min(100.0, float(pct_str)))
                    _update_job(
                        job_id,
                        status="processing",
                        progress=round(0.1 + 0.85 * (pct / 100.0), 3),
                        message=f"Descargando y procesando ({pct:.0f}%)…",
                    )
                except ValueError:
                    pass
            else:
                last_lines.append(line)
                if len(last_lines) > 8:
                    last_lines.pop(0)

        return_code = proc.wait()
        with jobs_lock:
            if jobs.get(job_id, {}).get("status") == "cancelled":
                return

        if return_code != 0:
            detail = " | ".join(last_lines[-3:]) or f"yt-dlp terminó con código {return_code}"
            _update_job(
                job_id,
                status="failed",
                error=detail,
                message=detail,
            )
            return

        files = [f for f in job_dir.iterdir() if f.is_file() and not f.name.endswith(".part")]
        if not files:
            _update_job(
                job_id,
                status="failed",
                error="No se encontró el archivo generado.",
                message="No se encontró el archivo generado.",
            )
            return

        output_file = max(files, key=lambda f: f.stat().st_size)
        _update_job(
            job_id,
            status="completed",
            progress=1.0,
            message="Archivo listo para descargar.",
            output_url=f"/v1/files/{job_id}/{quote(output_file.name)}",
        )
    except Exception as exc:
        _update_job(
            job_id,
            status="failed",
            error=str(exc),
            message=f"Error en el worker: {exc}",
        )
    finally:
        with jobs_lock:
            processes.pop(job_id, None)


@app.post("/v1/jobs")
async def create_job(request: Request):
    _check_auth(request)
    body = await request.json()
    url = _validate_http_url(body.get("url", ""))
    task_id = body.get("task_id") or str(uuid.uuid4())
    job_id = str(uuid.uuid4())

    with jobs_lock:
        jobs[job_id] = {
            "job_id": job_id,
            "task_id": task_id,
            "status": "queued",
            "progress": 0.0,
            "message": "En cola…",
        }

    thread = threading.Thread(target=_run_job, args=(job_id, url, body), daemon=True)
    thread.start()

    return JSONResponse(
        content={
            "job_id": job_id,
            "status": "queued",
            "progress": 0.0,
            "message": "En cola…",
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


@app.get("/v1/files/{job_id}/{filename}")
async def download_file(job_id: str, filename: str):
    safe = _safe_filename(filename, "salida")
    target = (JOBS_ROOT / job_id / safe).resolve()
    root_resolved = (JOBS_ROOT / job_id).resolve()
    if root_resolved not in target.parents or not target.is_file():
        raise HTTPException(status_code=404, detail="Archivo no encontrado")
    return FileResponse(
        path=target,
        filename=target.name,
        media_type="application/octet-stream",
        headers=_cors_headers(),
    )


@app.delete("/v1/jobs/{job_id}")
async def delete_job(job_id: str, request: Request):
    _check_auth(request)
    with jobs_lock:
        if job_id in jobs:
            jobs[job_id]["status"] = "cancelled"
            jobs[job_id]["message"] = "Cancelado por el usuario."
        proc = processes.pop(job_id, None)
    if proc is not None:
        try:
            proc.terminate()
        except Exception:
            pass
    job_dir = JOBS_ROOT / job_id
    if job_dir.exists():
        shutil.rmtree(job_dir, ignore_errors=True)
    return JSONResponse(content={}, headers=_cors_headers(), status_code=204)
