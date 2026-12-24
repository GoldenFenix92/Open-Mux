import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/errors/error_utils.dart';
import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/entities/processing_task.dart';
import '../../domain/errors/engine_exception.dart';
import '../../domain/engines/media_engine_adapter.dart';

/// Adaptador de motor de procesamiento para OmniRoute API.
///
/// Protocolo OmniRoute (basado en la estructura /v1):
/// - `POST {base}/v1/inspect` con `{ "url": "..." }` → metadatos JSON.
/// - `POST {base}/v1/jobs` con el cuerpo de [ProcessingRequest.toJson] →
///   `{ "job_id": "...", "status": "queued", "progress": 0.0 }`.
/// - `GET {base}/v1/jobs/{job_id}` → estado, progreso, mensaje y, al
///   completarse, `output_url`.
/// - `DELETE {base}/v1/jobs/{job_id}` → cancelación best-effort.
class OmniRouteMediaEngineAdapter implements MediaEngineAdapter {
  OmniRouteMediaEngineAdapter({
    required Uri baseUri,
    http.Client? client,
    this.apiToken = '',
    this.pollInterval = const Duration(milliseconds: 900),
    this.requestTimeout = const Duration(seconds: 30),
  }) : _baseUri = _normalizeBaseUri(baseUri),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _baseUri;
  final http.Client _client;
  final bool _ownsClient;
  final Duration pollInterval;
  final Duration requestTimeout;
  final String apiToken;
  final Map<String, String> _jobByTask = <String, String>{};
  final Set<String> _cancelledTasks = <String>{};

  Map<String, String> get _headers => <String, String>{
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (apiToken.trim().isNotEmpty)
      'Authorization': 'Bearer ${apiToken.trim()}',
  };

  @override
  String get id => 'omniroute';

  @override
  String get name => 'OmniRoute (${_baseUri.host})';

  @override
  MediaEngineKind get kind => MediaEngineKind.worker;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities();

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    try {
      final response = await _client
          .post(
            _endpoint('v1/inspect'),
            headers: _headers,
            body: jsonEncode(<String, Object?>{'url': source.toString()}),
          )
          .timeout(requestTimeout);
      final decoded = _decodeBody(response);
      if (!_isSuccess(response.statusCode)) {
        throw EngineException(
          _errorMessage(decoded, response.statusCode),
          code: 'http_${response.statusCode}',
        );
      }
      if (decoded is! Map) {
        throw const EngineException(
          'La API de OmniRoute devolvió una respuesta de inspección inválida.',
        );
      }
      return MediaMetadata.fromJson(Map<String, dynamic>.from(decoded));
    } on EngineException {
      rethrow;
    } catch (error) {
      throw EngineException(describeError(error));
    }
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    final taskId = request.taskId;
    try {
      final response = await _client
          .post(
            _endpoint('v1/jobs'),
            headers: _headers,
            body: jsonEncode(request.toJson()),
          )
          .timeout(requestTimeout);
      final decoded = _decodeBody(response);
      if (!_isSuccess(response.statusCode)) {
        yield ProcessingFailed(
          message: _errorMessage(decoded, response.statusCode),
          code: 'http_${response.statusCode}',
        );
        return;
      }
      if (decoded is! Map) {
        yield const ProcessingFailed(
          message:
              'La API de OmniRoute devolvió una respuesta de trabajo inválida.',
        );
        return;
      }
      final map = Map<String, dynamic>.from(decoded);
      final jobId = (map['job_id'] ?? map['id'])?.toString();
      if (jobId == null || jobId.isEmpty) {
        yield const ProcessingFailed(
          message: 'La API de OmniRoute no devolvió el identificador job_id.',
        );
        return;
      }
      _jobByTask[taskId] = jobId;

      final initialProgress = _readProgress(map['progress']) ?? 0.02;
      final initialMessage = _readMessage(map['message']);
      yield ProcessingProgress(
        status: ProcessingTaskStatus.analyzing,
        progress: initialProgress,
        message:
            initialMessage ??
            'Trabajo aceptado por OmniRoute; analizando contenido…',
      );

      while (true) {
        if (_cancelledTasks.contains(taskId)) return;
        await Future<void>.delayed(pollInterval);
        if (_cancelledTasks.contains(taskId)) return;

        final statusResponse = await _client
            .get(
              _endpoint('v1/jobs/${Uri.encodeComponent(jobId)}'),
              headers: _headers,
            )
            .timeout(requestTimeout);
        final statusBody = _decodeBody(statusResponse);
        if (!_isSuccess(statusResponse.statusCode)) {
          yield ProcessingFailed(
            message: _errorMessage(statusBody, statusResponse.statusCode),
            code: 'http_${statusResponse.statusCode}',
          );
          return;
        }
        if (statusBody is! Map) {
          yield const ProcessingFailed(
            message:
                'La API de OmniRoute devolvió un estado de trabajo inválido.',
          );
          return;
        }

        final data = Map<String, dynamic>.from(statusBody);
        final rawStatus = (data['status'] as String? ?? '')
            .trim()
            .toLowerCase();
        final progress = _readProgress(data['progress']) ?? 0.0;
        final message = _readMessage(data['message']);

        switch (rawStatus) {
          case 'queued':
            yield ProcessingProgress(
              status: ProcessingTaskStatus.analyzing,
              progress: progress,
              message: message ?? 'En cola en OmniRoute…',
            );
          case 'analyzing':
            yield ProcessingProgress(
              status: ProcessingTaskStatus.analyzing,
              progress: progress,
              message: message ?? 'Analizando contenido en OmniRoute…',
            );
          case 'processing':
            yield ProcessingProgress(
              status: ProcessingTaskStatus.processing,
              progress: progress,
              message: message ?? 'Procesando contenido en OmniRoute…',
            );
          case 'completed':
          case 'done':
          case 'finished':
            yield ProcessingCompleted(
              outputLocation: _resolveOutputLocation(data, jobId),
            );
            return;
          case 'failed':
          case 'error':
            yield ProcessingFailed(
              message:
                  _readErrorDetail(data['error']) ??
                  message ??
                  'OmniRoute reportó un error al procesar la tarea.',
            );
            return;
          case 'cancelled':
          case 'canceled':
            yield ProcessingCancelled(
              message ?? 'La tarea fue cancelada en OmniRoute.',
            );
            return;
          default:
            yield ProcessingProgress(
              progress: progress.clamp(0.0, 1.0),
              message: message ?? 'Estado de OmniRoute: $rawStatus',
            );
        }
      }
    } on EngineException catch (error) {
      yield ProcessingFailed(message: error.message, code: error.code);
    } catch (error) {
      yield ProcessingFailed(message: describeError(error));
    } finally {
      _jobByTask.remove(taskId);
      _cancelledTasks.remove(taskId);
    }
  }

  @override
  Future<void> cancel(String taskId) async {
    _cancelledTasks.add(taskId);
    final jobId = _jobByTask[taskId];
    if (jobId == null) return;
    try {
      await _client
          .delete(
            _endpoint('v1/jobs/${Uri.encodeComponent(jobId)}'),
            headers: _headers,
          )
          .timeout(requestTimeout);
    } catch (_) {
      // La cancelación local ya quedó registrada; OmniRoute puede limpiar después.
    }
  }

  @override
  Future<void> dispose() async {
    _cancelledTasks.clear();
    _jobByTask.clear();
    if (_ownsClient) {
      _client.close();
    }
  }

  Uri _endpoint(String relativePath) => _baseUri.resolve(relativePath);

  static Uri _normalizeBaseUri(Uri uri) {
    if (!uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw ArgumentError.value(
        uri.toString(),
        'baseUri',
        'Debe ser una URL http(s) válida con host.',
      );
    }
    final normalizedPath = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: normalizedPath);
  }

  static bool _isSuccess(int statusCode) =>
      statusCode >= 200 && statusCode < 300;

  static Object? _decodeBody(http.Response response) {
    final raw = response.body.trim();
    if (raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      if (_isSuccess(response.statusCode)) {
        throw const EngineException(
          'La API de OmniRoute devolvió JSON inválido.',
        );
      }
      return raw;
    }
  }

  static String _errorMessage(Object? decoded, int statusCode) {
    if (decoded is Map) {
      final message =
          _readErrorDetail(decoded['error']) ??
          _readMessage(decoded['message']) ??
          _readMessage(decoded['detail']);
      if (message != null) return message;
    } else if (decoded is String && decoded.trim().isNotEmpty) {
      return decoded.trim();
    }
    return 'OmniRoute respondió con HTTP $statusCode.';
  }

  /// Lee un error que puede ser una cadena o un objeto con `message`/`detail`.
  static String? _readErrorDetail(Object? value) {
    final direct = _readMessage(value);
    if (direct != null) return direct;
    if (value is Map) {
      return _readMessage(value['message']) ??
          _readMessage(value['error']) ??
          _readMessage(value['detail']);
    }
    return null;
  }

  static double? _readProgress(Object? value) {
    if (value is num) return value.toDouble().clamp(0.0, 1.0);
    return null;
  }

  static String? _readMessage(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }

  String _resolveOutputLocation(Map<String, dynamic> data, String jobId) {
    final raw =
        _readMessage(data['output_url']) ??
        _readMessage(data['output_location']);
    if (raw == null) return 'omniroute://jobs/$jobId';
    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.hasScheme) return raw;
    return _baseUri.resolve(raw).toString();
  }
}

/// Alias de compatibilidad con el nombre anterior del adaptador.
class OmniRouteMediaProcessingBackend extends OmniRouteMediaEngineAdapter {
  OmniRouteMediaProcessingBackend({
    required super.baseUri,
    super.client,
    super.apiToken,
    super.pollInterval,
    super.requestTimeout,
  });
}
