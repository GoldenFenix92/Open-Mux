import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/process/process_runner.dart';
import '../../domain/entities/export_config.dart';
import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/media_orientation.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/entities/processing_task.dart';
import '../../domain/entities/quality_option.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/errors/engine_exception.dart';

/// Motor local de escritorio basado en binarios directos:
/// `yt-dlp` para inspección/descarga, `FFmpeg` para transcodificación y
/// `Deno` opcional como runtime JavaScript de yt-dlp.
///
/// - Inspección: `yt-dlp --dump-single-json --no-playlist --skip-download`.
/// - Descarga: `yt-dlp --newline --progress-template ...` con progreso
///   estructurado (`OPENMUX_PROGRESS ...`).
/// - Transcodificación: `ffmpeg -progress pipe:1 -nostats` con progreso real
///   calculado a partir de `out_time_us` y la duración conocida.
class LocalMediaEngineAdapter implements MediaEngineAdapter {
  LocalMediaEngineAdapter({
    required ProcessRunner processRunner,
    required DownloadGateway downloadGateway,
    this.ytDlpExecutable = 'yt-dlp',
    this.ffmpegExecutable = 'ffmpeg',
    this.denoExecutable = 'deno',
    this.executableResolver,
  }) : _processRunner = processRunner,
       _downloadGateway = downloadGateway;

  final ProcessRunner _processRunner;
  final DownloadGateway _downloadGateway;
  final String ytDlpExecutable;
  final String ffmpegExecutable;
  final String denoExecutable;

  /// Resuelve la ruta del binario instalado bajo demanda en la carpeta de la
  /// app (si existe); si no, devuelve el nombre del binario del PATH.
  final Future<String> Function(String executable)? executableResolver;

  Future<String> _resolveExecutable(String fallback) async {
    final resolver = executableResolver;
    if (resolver == null) return fallback;
    try {
      final resolved = (await resolver(fallback)).trim();
      return resolved.isEmpty ? fallback : resolved;
    } catch (_) {
      return fallback;
    }
  }

  final Set<String> _cancelledTasks = <String>{};
  final Map<String, ProcessSession> _sessions = <String, ProcessSession>{};
  final Map<String, ProcessSession> _inspectSessions =
      <String, ProcessSession>{};

  @override
  String get id => 'local';

  @override
  String get name => 'Motor local (yt-dlp + FFmpeg)';

  @override
  MediaEngineKind get kind => MediaEngineKind.local;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
    supportsDependencyUpdate: true,
    runsLocally: true,
  );

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    if (!_processRunner.supportsProcesses) {
      throw const EngineException(
        'El motor local no puede ejecutar procesos en esta plataforma.',
        code: 'local_unavailable',
      );
    }
    final executable = await _resolveExecutable(ytDlpExecutable);
    final result = await _processRunner.run(executable, <String>[
      '--dump-single-json',
      '--no-playlist',
      '--skip-download',
      '--no-warnings',
      '--no-color',
      source.toString(),
    ], timeout: const Duration(seconds: 90));
    if (result.timedOut) {
      throw const EngineException(
        'yt-dlp agotó el tiempo de espera al inspeccionar el enlace.',
        code: 'inspect_timeout',
      );
    }
    if (result.exitCode != 0) {
      throw EngineException(
        _ytDlpError(result),
        code: 'ytdlp_exit_${result.exitCode}',
      );
    }
    final stdout = result.stdout.trim();
    if (stdout.isEmpty) {
      throw const EngineException(
        'yt-dlp no devolvió metadatos para este enlace.',
        code: 'inspect_empty',
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(stdout);
    } catch (_) {
      throw const EngineException(
        'No se pudo interpretar la salida JSON de yt-dlp.',
        code: 'inspect_json',
      );
    }
    if (decoded is! Map) {
      throw const EngineException(
        'yt-dlp devolvió una estructura de metadatos inesperada.',
        code: 'inspect_json',
      );
    }
    return _metadataFromYtDlp(Map<String, dynamic>.from(decoded), source);
  }

  MediaMetadata _metadataFromYtDlp(Map<String, dynamic> json, Uri source) {
    final durationSeconds = _asDouble(json['duration']);
    final formats = <MediaFormatOption>[];
    final rawFormats = json['formats'];
    if (rawFormats is List) {
      for (final item in rawFormats) {
        if (item is! Map) continue;
        final format = Map<String, dynamic>.from(item);
        final formatId = _asString(format['format_id']) ?? 'format';
        final extension = _asString(format['ext']);
        final vcodec = _asString(format['vcodec']);
        final acodec = _asString(format['acodec']);
        final isAudioOnly = vcodec == 'none' && acodec != 'none';
        final note = _asString(format['format_note']);
        final labelParts = <String>[
          ?note,
          if (format['height'] is num) '${(format['height'] as num).round()}p',
          if (extension != null) extension.toUpperCase(),
        ];
        formats.add(
          MediaFormatOption(
            id: formatId,
            label: labelParts.isEmpty ? formatId : labelParts.join(' · '),
            extension: extension,
            isAudioOnly: isAudioOnly,
            width: _asInt(format['width']),
            height: _asInt(format['height']),
            fps: _asDouble(format['fps'])?.round(),
            bitrateKbps: _asDouble(format['tbr'])?.round(),
            fileSizeBytes:
                _asInt(format['filesize']) ?? _asInt(format['filesize_approx']),
            url: _asString(format['url']),
          ),
        );
      }
    }
    final title =
        _asString(json['title']) ??
        _asString(json['fulltitle']) ??
        'Contenido sin título';
    final topWidth = _asInt(json['width']);
    final topHeight = _asInt(json['height']);
    final topFps = _asDouble(json['fps'])?.round();
    // yt-dlp reporta un formato por pista; los formatos solo-audio indican al
    // menos una pista de audio disponible. Si no hay formatos, se deja en null
    // y MediaMetadata asume que el contenido incluye audio.
    final audioTracks = formats.where((format) => format.isAudioOnly).length;
    return MediaMetadata(
      title: title,
      author:
          _asString(json['uploader']) ??
          _asString(json['channel']) ??
          _asString(json['creator']),
      sourceUrl: _asString(json['webpage_url']) ?? source.toString(),
      duration: durationSeconds == null || durationSeconds < 0
          ? null
          : Duration(milliseconds: (durationSeconds * 1000).round()),
      thumbnailUrl: _asString(json['thumbnail']),
      platform:
          _asString(json['extractor_key']) ?? _asString(json['extractor']),
      availableFormats: List.unmodifiable(formats),
      originalWidth: topWidth,
      originalHeight: topHeight,
      originalFps: topFps,
      audioTrackCount: audioTracks > 0 ? audioTracks : null,
      originalCodec: _asString(json['vcodec']),
    );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) {
    final controller = StreamController<ProcessingEvent>();
    unawaited(_runProcess(request, controller));
    return controller.stream;
  }

  Future<void> _runProcess(
    ProcessingRequest request,
    StreamController<ProcessingEvent> out,
  ) async {
    void emit(ProcessingEvent event) {
      if (!out.isClosed) out.add(event);
    }

    final taskId = request.taskId;
    _cancelledTasks.remove(taskId);
    Directory? tempDir;
    try {
      if (!_processRunner.supportsProcesses) {
        emit(
          const ProcessingFailed(
            message:
                'El motor local no puede ejecutar procesos en esta plataforma.',
            code: 'local_unavailable',
          ),
        );
        return;
      }
      emit(
        const ProcessingProgress(
          status: ProcessingTaskStatus.analyzing,
          progress: 0.02,
          message: 'Resolviendo formato con yt-dlp…',
        ),
      );

      final fileName = request.resolvedFileName;
      String? outputPath = request.outputPath?.trim();
      if (outputPath == null || outputPath.isEmpty) {
        outputPath = await _downloadGateway.resolveOutputPath(fileName);
      } else {
        // Si el usuario eligió una carpeta nueva, se crea antes de que FFmpeg
        // intente escribir el archivo final.
        final parent = Directory(p.dirname(outputPath));
        if (!await parent.exists()) {
          await parent.create(recursive: true);
        }
      }
      if (outputPath == null || outputPath.isEmpty) {
        emit(
          const ProcessingFailed(
            message:
                'No se pudo resolver la carpeta de descargas para el archivo de salida.',
            code: 'output_path',
          ),
        );
        return;
      }
      tempDir = await Directory.systemTemp.createTemp(
        'openmux_${_safeId(taskId)}_',
      );

      final downloadSucceeded = await _downloadSource(request, tempDir, emit);
      if (!downloadSucceeded) return;

      final sourceFile = _findSourceFile(tempDir);
      if (sourceFile == null) {
        emit(
          const ProcessingFailed(
            message:
                'yt-dlp terminó sin generar un archivo de origen utilizable.',
            code: 'source_missing',
          ),
        );
        return;
      }

      final transcodeOk = await _transcode(
        request: request,
        source: sourceFile,
        outputPath: outputPath,
        emit: emit,
      );
      if (transcodeOk) {
        emit(ProcessingCompleted(outputLocation: outputPath));
      }
    } on EngineException catch (error) {
      emit(ProcessingFailed(message: error.message, code: error.code));
    } catch (error) {
      emit(ProcessingFailed(message: '$error'));
    } finally {
      _sessions.remove(taskId);
      _inspectSessions.remove(taskId);
      _cancelledTasks.remove(taskId);
      if (tempDir != null) {
        try {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        } catch (_) {
          // Archivos temporales retenidos por el sistema: se limpian después.
        }
      }
      if (!out.isClosed) {
        await out.close();
      }
    }
  }

  /// Descarga la fuente y emite progreso estructurado 0.04–0.55.
  ///
  /// YouTube y otros extractores pueden devolver errores transitorios (por
  /// ejemplo `HTTP Error 403: Forbidden` sobre una URL firmada caducada). En
  /// ese caso se reintenta la invocación completa de yt-dlp para obtener URLs
  /// nuevas antes de dar la tarea por fallida.
  Future<bool> _downloadSource(
    ProcessingRequest request,
    Directory tempDir,
    void Function(ProcessingEvent event) emit,
  ) async {
    final taskId = request.taskId;
    final export = request.export;
    final args = <String>[
      '--newline',
      '--no-color',
      '--no-playlist',
      '--no-warnings',
      '--progress-template',
      'download:OPENMUX_PROGRESS %(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_estimate)s|%(progress.downloaded_bytes)s',
      '-o',
      p.join(tempDir.path, 'source.%(ext)s'),
    ];
    if (export is VideoExportConfiguration) {
      final height = export.resolution.height ?? 1080;
      args.addAll(<String>[
        '-f',
        'bv*[height<=$height]+ba/b[height<=$height]/bv*+ba/b',
        '--merge-output-format',
        'mkv',
      ]);
    } else {
      args.addAll(<String>['-f', 'ba/b']);
    }
    args.add(request.sourceUrl);

    const maxAttempts = 3;
    final ytDlpExecutablePath = await _resolveExecutable(ytDlpExecutable);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (_cancelledTasks.contains(taskId)) {
        emit(const ProcessingCancelled('Cancelada por el usuario.'));
        return false;
      }
      if (attempt > 1) {
        emit(
          ProcessingProgress(
            status: ProcessingTaskStatus.processing,
            progress: 0.04,
            message:
                'Reintentando descarga con yt-dlp (intento $attempt/$maxAttempts)…',
          ),
        );
        await Future<void>.delayed(const Duration(seconds: 2));
        await _clearPartialSource(tempDir);
      }

      final session = _processRunner.start(ytDlpExecutablePath, args);
      _sessions[taskId] = session;
      final errorLines = <String>[];
      var lastReportedPercent = -1.0;

      await for (final line in session.lines) {
        if (_cancelledTasks.contains(taskId)) {
          await session.kill();
          break;
        }
        final text = line.line.trim();
        if (text.isEmpty) continue;
        if (text.contains('OPENMUX_PROGRESS')) {
          final payload = text
              .substring(
                text.indexOf('OPENMUX_PROGRESS') + 'OPENMUX_PROGRESS'.length,
              )
              .trim();
          final parts = payload.split('|');
          final percentMatch = RegExp(
            r'([\d.]+)',
          ).firstMatch(parts.isNotEmpty ? parts[0] : '');
          final parsedPercent = percentMatch == null
              ? null
              : double.tryParse(percentMatch.group(1)!);
          final double? percent = parsedPercent?.clamp(0.0, 100.0).toDouble();
          if (percent != null &&
              ((percent - lastReportedPercent).abs() >= 0.4 ||
                  percent == 100)) {
            lastReportedPercent = percent;
            final speed = parts.length > 1 ? parts[1].trim() : '';
            final eta = parts.length > 2 ? parts[2].trim() : '';
            final details = <String>[
              if (speed.isNotEmpty && speed != 'N/A') speed,
              if (eta.isNotEmpty && eta != 'N/A') 'ETA $eta',
            ].join(' · ');
            emit(
              ProcessingProgress(
                status: ProcessingTaskStatus.processing,
                progress: (0.04 + (percent / 100) * 0.51).clamp(0.04, 0.55),
                message:
                    'Descargando fuente con yt-dlp… ${percent.toStringAsFixed(1)}%${details.isEmpty ? '' : ' · $details'}',
              ),
            );
          }
        } else if (line.isError) {
          errorLines.add(text);
          if (errorLines.length > 6) errorLines.removeAt(0);
        }
      }

      final exitCode = await session.exitCode;
      if (_cancelledTasks.contains(taskId)) {
        emit(const ProcessingCancelled('Cancelada por el usuario.'));
        return false;
      }
      if (exitCode == 0) {
        emit(
          ProcessingProgress(
            status: ProcessingTaskStatus.processing,
            progress: 0.55,
            message: 'Descarga completada; preparando transcodificación…',
          ),
        );
        return true;
      }

      final errorText = errorLines.join('\n');
      final detail = errorLines.isEmpty
          ? 'código de salida $exitCode'
          : errorLines.last;
      if (exitCode == 127) {
        emit(
          ProcessingFailed(
            message:
                'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda en Open Mux o añádelo al PATH.',
            code: 'ytdlp_missing',
          ),
        );
        return false;
      }
      final canRetry =
          attempt < maxAttempts &&
          _isTransientYtDlpFailure(exitCode, errorText);
      if (!canRetry) {
        emit(
          ProcessingFailed(
            message: 'yt-dlp no pudo descargar el contenido: $detail',
            code: 'ytdlp_exit_$exitCode',
          ),
        );
        return false;
      }
    }
    return false;
  }

  Future<void> _clearPartialSource(Directory tempDir) async {
    try {
      await for (final entity in tempDir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (name.startsWith('source.')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Si algún archivo temporal no se puede borrar, yt-dlp lo sobrescribe.
    }
  }

  static bool _isTransientYtDlpFailure(int exitCode, String errorText) {
    if (exitCode == 127) return false;
    final text = errorText.toLowerCase();
    return text.contains('http error 403') ||
        text.contains('http error 429') ||
        RegExp(r'http error 5\d\d').hasMatch(text) ||
        text.contains('unable to download video data') ||
        text.contains('timed out') ||
        text.contains('timeout') ||
        text.contains('temporary failure') ||
        text.contains('connection') ||
        text.contains('reset by peer') ||
        text.contains('incompleteread');
  }

  /// Transcodifica con FFmpeg y emite progreso real 0.56–0.99.
  Future<bool> _transcode({
    required ProcessingRequest request,
    required File source,
    required String outputPath,
    required void Function(ProcessingEvent event) emit,
  }) async {
    final taskId = request.taskId;
    final export = request.export;
    final args = <String>[
      '-hide_banner',
      '-y',
      '-i',
      source.path,
      '-progress',
      'pipe:1',
      '-nostats',
    ];

    if (export is VideoExportConfiguration) {
      final height = export.resolution.height ?? 1080;
      final fps = export.frameRate.fps ?? 30;
      args.addAll(<String>[
        '-map',
        '0:v:0?',
        '-map',
        '0:a:0?',
        '-vf',
        _videoFilter(export, height),
        '-r',
        '$fps',
      ]);
      if (export.orientation.isForced) {
        args.addAll(<String>['-metadata:s:v:0', 'rotate=0']);
      }
      switch (export.codec) {
        case VideoCodec.h264:
          args.addAll(<String>[
            '-c:v',
            'libx264',
            '-preset',
            'medium',
            '-crf',
            '20',
            '-pix_fmt',
            'yuv420p',
          ]);
        case VideoCodec.vp9:
          args.addAll(<String>[
            '-c:v',
            'libvpx-vp9',
            '-crf',
            '32',
            '-b:v',
            '0',
            '-row-mt',
            '1',
            '-deadline',
            'good',
            '-cpu-used',
            '2',
          ]);
        case VideoCodec.av1:
          args.addAll(<String>[
            '-c:v',
            'libsvtav1',
            '-preset',
            '6',
            '-crf',
            '30',
            '-pix_fmt',
            'yuv420p',
          ]);
      }
      final useOpus =
          export.container == VideoContainer.webm ||
          (export.container == VideoContainer.mkv &&
              export.codec == VideoCodec.vp9);
      if (useOpus) {
        args.addAll(<String>['-c:a', 'libopus', '-b:a', '160k']);
      } else {
        args.addAll(<String>['-c:a', 'aac', '-b:a', '192k']);
      }
      if (export.container == VideoContainer.mp4 ||
          export.container == VideoContainer.mov) {
        args.addAll(<String>['-movflags', '+faststart']);
      }
    } else if (export is AudioExportConfiguration) {
      final encoder = switch (export.format) {
        AudioFormat.mp3 => 'libmp3lame',
        AudioFormat.m4a => 'aac',
        AudioFormat.opus => 'libopus',
      };
      args.addAll(<String>[
        '-map',
        '0:a:0?',
        '-vn',
        '-c:a',
        encoder,
        '-b:a',
        '${export.bitrateKbps}k',
      ]);
    }
    args.add(outputPath);

    emit(
      ProcessingProgress(
        status: ProcessingTaskStatus.processing,
        progress: 0.56,
        message: 'Transcodificando con FFmpeg (${export.summary})…',
      ),
    );
    final ProcessSession session;
    try {
      final executable = await _resolveExecutable(ffmpegExecutable);
      session = _processRunner.start(executable, args);
    } on ProcessException catch (error) {
      emit(
        ProcessingFailed(
          message: 'No se pudo iniciar FFmpeg: ${error.message}',
          code: 'ffmpeg_start',
        ),
      );
      return false;
    }
    _sessions[taskId] = session;
    final errorLines = <String>[];
    final duration = request.durationSeconds;
    var lastFraction = -1.0;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

    await for (final line in session.lines) {
      if (_cancelledTasks.contains(taskId)) {
        await session.kill();
        break;
      }
      final text = line.line.trim();
      if (text.isEmpty) continue;
      if (text.startsWith('out_time_us=') || text.startsWith('out_time_ms=')) {
        final raw = text.substring(text.indexOf('=') + 1);
        final microseconds = int.tryParse(raw);
        if (microseconds == null || microseconds < 0) continue;
        final seconds = microseconds / 1000000;
        final double fraction;
        if (duration != null && duration > 0) {
          fraction = (seconds / duration).clamp(0.0, 1.0);
        } else {
          // Sin duración conocida: progreso asintótico basado en tiempo.
          fraction = (1 - 1 / (1 + seconds / 45)).clamp(0.0, 0.98);
        }
        final now = DateTime.now();
        if ((fraction - lastFraction).abs() >= 0.008 ||
            now.difference(lastEmit) > const Duration(milliseconds: 700)) {
          lastFraction = fraction;
          lastEmit = now;
          final progress = 0.56 + fraction * 0.43;
          emit(
            ProcessingProgress(
              status: ProcessingTaskStatus.processing,
              progress: progress.clamp(0.56, 0.99),
              message:
                  'Transcodificando con FFmpeg… ${(fraction * 100).toStringAsFixed(1)}%',
            ),
          );
        }
      } else if (line.isError) {
        errorLines.add(text);
        if (errorLines.length > 8) errorLines.removeAt(0);
      }
    }

    final exitCode = await session.exitCode;
    if (_cancelledTasks.contains(taskId)) {
      emit(const ProcessingCancelled('Cancelada por el usuario.'));
      return false;
    }
    if (exitCode != 0) {
      final detail = errorLines.isEmpty
          ? 'código de salida $exitCode'
          : errorLines.last;
      emit(
        ProcessingFailed(
          message: 'FFmpeg no pudo transcodificar el contenido: $detail',
          code: 'ffmpeg_exit_$exitCode',
        ),
      );
      return false;
    }
    emit(
      ProcessingProgress(
        status: ProcessingTaskStatus.processing,
        progress: 0.995,
        message: 'Archivo final generado.',
      ),
    );
    return true;
  }

  static String _videoFilter(VideoExportConfiguration export, int height) {
    final target = export.orientation.forcedDetected;
    if (target == null) {
      return 'scale=-2:$height';
    }
    final int canvasWidth;
    final int canvasHeight;
    switch (target) {
      case DetectedOrientation.landscape:
        canvasWidth = _even((height * 16 / 9).round());
        canvasHeight = _even(height);
      case DetectedOrientation.portrait:
        canvasWidth = _even(height);
        canvasHeight = _even((height * 16 / 9).round());
      case DetectedOrientation.square:
        canvasWidth = _even(height);
        canvasHeight = _even(height);
    }
    return 'scale=$canvasWidth:$canvasHeight:force_original_aspect_ratio=decrease,'
        'pad=$canvasWidth:$canvasHeight:(ow-iw)/2:(oh-ih)/2:black';
  }

  static int _even(int value) => value.isEven ? value : value + 1;

  File? _findSourceFile(Directory tempDir) {
    File? selected;
    var selectedSize = -1;
    for (final entity in tempDir.listSync()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.startsWith('source.')) continue;
      if (name.endsWith('.part') || name.endsWith('.ytdl')) continue;
      final size = entity.lengthSync();
      if (size > selectedSize) {
        selected = entity;
        selectedSize = size;
      }
    }
    return selected;
  }

  String _ytDlpError(ProcessRunResult result) {
    if (result.exitCode == 127) {
      return 'No se encontró yt-dlp. Descárgalo e instálalo bajo demanda en Open Mux o añádelo al PATH.';
    }
    final stderrLines = result.stderr
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (stderrLines.isNotEmpty) {
      return 'yt-dlp falló: ${stderrLines.last}';
    }
    return 'yt-dlp falló con código ${result.exitCode}.';
  }

  static String _safeId(String raw) =>
      raw.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  static String? _asString(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return null;
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  @override
  Future<void> cancel(String taskId) async {
    _cancelledTasks.add(taskId);
    final session = _sessions.remove(taskId) ?? _inspectSessions.remove(taskId);
    if (session != null) {
      await session.kill();
    }
  }

  @override
  Future<void> dispose() async {
    for (final session in _sessions.values) {
      try {
        await session.kill();
      } catch (_) {}
    }
    _sessions.clear();
    _inspectSessions.clear();
    _cancelledTasks.clear();
  }
}

LocalMediaEngineAdapter createLocalMediaEngine({
  required ProcessRunner processRunner,
  required DownloadGateway downloadGateway,
  Future<String> Function(String executable)? executableResolver,
}) {
  return LocalMediaEngineAdapter(
    processRunner: processRunner,
    downloadGateway: downloadGateway,
    executableResolver: executableResolver,
  );
}
