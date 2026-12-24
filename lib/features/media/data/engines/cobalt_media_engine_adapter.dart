import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/errors/error_utils.dart';
import '../../domain/entities/export_config.dart';
import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/entities/processing_task.dart';
import '../../domain/entities/quality_option.dart';
import '../../domain/engines/media_engine_adapter.dart';
import '../../domain/errors/engine_exception.dart';

/// Adaptador para una instancia autohospedada de Cobalt.
///
/// Cobalt expone un único endpoint `POST /` que devuelve un enlace de descarga
/// (`tunnel`/`redirect`) o un `picker`. No dispone de endpoint nativo de
/// metadatos, por lo que [inspect] sintetiza metadatos mínimos a partir de la
/// URL (título provisional, plataforma = host) y documenta la limitación.
class CobaltMediaEngineAdapter implements MediaEngineAdapter {
  CobaltMediaEngineAdapter({
    required Uri baseUri,
    http.Client? client,
    this.apiToken = '',
    this.requestTimeout = const Duration(seconds: 45),
  }) : _baseUri = _normalizeBaseUri(baseUri),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  final Uri _baseUri;
  final http.Client _client;
  final bool _ownsClient;
  final String apiToken;
  final Duration requestTimeout;
  final Set<String> _cancelledTasks = <String>{};

  @override
  String get id => 'cobalt';

  @override
  String get name => 'Cobalt (${_baseUri.host})';

  @override
  MediaEngineKind get kind => MediaEngineKind.cobalt;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
    supportsDependencyUpdate: false,
    runsLocally: false,
  );

  Map<String, String> get _headers => <String, String>{
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (apiToken.trim().isNotEmpty)
      'Authorization': 'Api-Key ${apiToken.trim()}',
  };

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    final lastSegment = source.pathSegments.isNotEmpty
        ? Uri.decodeComponent(source.pathSegments.last)
        : '';
    final slug = lastSegment.replaceAll(RegExp(r'[-_+]+'), ' ').trim();
    final title = slug.isEmpty
        ? 'Contenido de ${source.host}'
        : _capitalize(slug);
    return MediaMetadata(
      title: title,
      author: null,
      sourceUrl: source.toString(),
      duration: null,
      thumbnailUrl: null,
      platform: source.host,
      availableFormats: const <MediaFormatOption>[
        MediaFormatOption(
          id: 'cobalt-video',
          label: 'Video (calidad gestionada por Cobalt)',
          extension: 'mp4',
        ),
        MediaFormatOption(
          id: 'cobalt-audio',
          label: 'Audio (formato gestionado por Cobalt)',
          extension: 'mp3',
          isAudioOnly: true,
        ),
      ],
    );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    final taskId = request.taskId;
    _cancelledTasks.remove(taskId);
    try {
      yield const ProcessingProgress(
        status: ProcessingTaskStatus.analyzing,
        progress: 0.08,
        message: 'Solicitando descarga a Cobalt…',
      );
      final body = _buildRequestBody(request);
      final response = await _client
          .post(_baseUri, headers: _headers, body: jsonEncode(body))
          .timeout(requestTimeout);
      if (_cancelledTasks.contains(taskId)) {
        yield const ProcessingCancelled();
        return;
      }

      final decoded = _decode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        yield ProcessingFailed(
          message: _describeError(decoded, response.statusCode),
          code: 'cobalt_http_${response.statusCode}',
        );
        return;
      }
      if (decoded is! Map) {
        yield const ProcessingFailed(
          message: 'Cobalt devolvió una respuesta con formato inválido.',
        );
        return;
      }
      final data = Map<String, dynamic>.from(decoded);
      final status = (data['status'] as String? ?? '').trim().toLowerCase();

      if (status == 'error') {
        yield ProcessingFailed(message: _friendlyError(data));
        return;
      }
      if (status == 'picker') {
        final picker = data['picker'];
        if (picker is List && picker.isNotEmpty) {
          final first = picker.first;
          final url = first is Map ? _readString(first['url']) : null;
          if (url != null) {
            yield ProcessingProgress(
              status: ProcessingTaskStatus.processing,
              progress: 0.7,
              message: 'Cobalt devolvió varias opciones; se usó la primera.',
            );
            yield ProcessingCompleted(outputLocation: _absoluteUrl(url));
            return;
          }
        }
        yield const ProcessingFailed(
          message: 'Cobalt devolvió un selector sin enlaces utilizables.',
        );
        return;
      }
      final rawUrl =
          _readString(data['url']) ??
          _readString(data['tunnel']) ??
          _readString(data['audio']);
      if (rawUrl == null) {
        if (status == 'local-processing') {
          yield const ProcessingFailed(
            message:
                'Esta instancia de Cobalt usa procesamiento local (tunnel) y no devolvió un enlace de descarga.',
          );
        } else {
          yield const ProcessingFailed(
            message: 'Cobalt no devolvió un enlace de descarga (url/tunnel).',
          );
        }
        return;
      }
      yield ProcessingProgress(
        status: ProcessingTaskStatus.processing,
        progress: 0.85,
        message: 'Enlace de descarga listo en Cobalt.',
      );
      if (_cancelledTasks.contains(taskId)) {
        yield const ProcessingCancelled();
        return;
      }
      yield ProcessingCompleted(outputLocation: _absoluteUrl(rawUrl));
    } on TimeoutException {
      yield const ProcessingFailed(
        message: 'Cobalt no respondió a tiempo. Revisa la URL de la instancia.',
      );
    } on EngineException catch (error) {
      yield ProcessingFailed(message: error.message, code: error.code);
    } catch (error) {
      yield ProcessingFailed(message: describeError(error));
    } finally {
      _cancelledTasks.remove(taskId);
    }
  }

  Map<String, Object?> _buildRequestBody(ProcessingRequest request) {
    final export = request.export;
    if (export is AudioExportConfiguration) {
      final format = switch (export.format) {
        AudioFormat.mp3 => 'mp3',
        AudioFormat.m4a => 'best',
        AudioFormat.opus => 'opus',
      };
      return <String, Object?>{
        'url': request.sourceUrl,
        'downloadMode': 'audio',
        'audioFormat': format,
        'filenameStyle': 'basic',
      };
    }
    if (export is VideoExportConfiguration) {
      final height = export.resolution.height ?? 1080;
      return <String, Object?>{
        'url': request.sourceUrl,
        'downloadMode': 'auto',
        'videoQuality': height >= 2160 ? '2160' : '$height',
        'youtubeVideoCodec': switch (export.codec) {
          VideoCodec.h264 => 'h264',
          VideoCodec.vp9 => 'vp9',
          VideoCodec.av1 => 'av1',
        },
        'filenameStyle': 'basic',
      };
    }
    return <String, Object?>{
      'url': request.sourceUrl,
      'filenameStyle': 'basic',
    };
  }

  String _absoluteUrl(String raw) {
    final trimmed = raw.trim();
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null && parsed.hasScheme) return trimmed;
    return _baseUri.resolve(trimmed).toString();
  }

  String _describeError(Object? decoded, int statusCode) {
    if (decoded is Map) {
      final detail = _friendlyError(Map<String, dynamic>.from(decoded));
      if (detail.isNotEmpty) return detail;
    }
    return 'Cobalt respondió con HTTP $statusCode.';
  }

  String _friendlyError(Map<String, dynamic> data) {
    final text = _readString(data['text']);
    final error = data['error'];
    final code = error is Map ? _readString(error['code']) : _readString(error);
    final mapping = <String, String>{
      'error.api.link.unsupported': 'Cobalt no soporta este enlace.',
      'error.api.link.invalid': 'El enlace no es válido para Cobalt.',
      'error.api.link.missing': 'Falta el enlace en la petición a Cobalt.',
      'error.api.link.no_audio':
          'El contenido no tiene pista de audio para extraer.',
      'error.api.rate_limit':
          'Se alcanzó el límite de peticiones de la instancia Cobalt.',
      'error.api.auth.key.missing':
          'La instancia Cobalt requiere un token (Api-Key).',
      'error.api.auth.key.invalid': 'El token de Cobalt no es válido.',
      'error.api.fetch.tunnel': 'Cobalt no pudo crear el túnel de descarga.',
    };
    if (code != null && mapping.containsKey(code)) {
      final base = mapping[code]!;
      return text == null || text.isEmpty ? base : '$base ($text)';
    }
    if (text != null && text.isNotEmpty) return 'Cobalt: $text';
    if (code != null && code.isNotEmpty) return 'Cobalt: $code';
    return 'Cobalt devolvió un error desconocido.';
  }

  static String? _readString(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static Object? _decode(String body) {
    final raw = body.trim();
    if (raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return raw;
    }
  }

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
    final normalizedPath = uri.path.isEmpty
        ? '/'
        : (uri.path.endsWith('/') ? uri.path : '${uri.path}/');
    return uri.replace(path: normalizedPath, query: null, fragment: null);
  }

  @override
  Future<void> cancel(String taskId) async {
    _cancelledTasks.add(taskId);
  }

  @override
  Future<void> dispose() async {
    _cancelledTasks.clear();
    if (_ownsClient) _client.close();
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
