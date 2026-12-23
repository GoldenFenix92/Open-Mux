import './media_orientation.dart';

/// Formato individual que el backend reporta como disponible para un contenido.
class MediaFormatOption {
  const MediaFormatOption({
    required this.id,
    required this.label,
    this.extension,
    this.isAudioOnly = false,
    this.width,
    this.height,
    this.fps,
    this.bitrateKbps,
    this.fileSizeBytes,
    this.url,
  });

  final String id;
  final String label;
  final String? extension;
  final bool isAudioOnly;
  final int? width;
  final int? height;
  final int? fps;
  final int? bitrateKbps;
  final int? fileSizeBytes;
  final String? url;

  factory MediaFormatOption.fromJson(Map<String, dynamic> json) {
    final kind = (json['kind'] as String?)?.toLowerCase();
    return MediaFormatOption(
      id: _asString(json['id']) ?? 'format',
      label: _asString(json['label']) ?? 'Formato',
      extension: _asString(json['extension']),
      isAudioOnly: kind == 'audio' || json['audio_only'] == true,
      width: _asInt(json['width']),
      height: _asInt(json['height']),
      fps: _asInt(json['fps']),
      bitrateKbps: _asInt(json['bitrate_kbps']),
      fileSizeBytes: _asInt(json['file_size_bytes']),
      url: _asString(json['url']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'label': label,
    'extension': extension,
    'kind': isAudioOnly ? 'audio' : 'video',
    'width': width,
    'height': height,
    'fps': fps,
    'bitrate_kbps': bitrateKbps,
    'file_size_bytes': fileSizeBytes,
    'url': url,
  };
}

/// Metadatos básicos obtenidos al inspeccionar un enlace.
class MediaMetadata {
  const MediaMetadata({
    required this.title,
    this.author,
    this.sourceUrl,
    this.duration,
    this.thumbnailUrl,
    this.platform,
    this.availableFormats = const <MediaFormatOption>[],
    this.originalWidth,
    this.originalHeight,
    this.originalFps,
    this.audioTrackCount,
    this.originalCodec,
  });

  final String title;
  final String? author;
  final String? sourceUrl;
  final Duration? duration;
  final String? thumbnailUrl;
  final String? platform;
  final List<MediaFormatOption> availableFormats;

  /// Resolución/FPS declarados por el extractor para el video original.
  final int? originalWidth;
  final int? originalHeight;
  final int? originalFps;

  /// Número estimado de pistas de audio reportadas (si el motor lo expone).
  final int? audioTrackCount;

  /// Códec dominante del formato de video de mayor calidad, si se conoce.
  final String? originalCodec;

  int? get resolvedWidth =>
      originalWidth ?? _largestVideoFormat()?.width;

  int? get resolvedHeight =>
      originalHeight ?? _largestVideoFormat()?.height;

  int? get resolvedFps {
    if (originalFps != null && originalFps! > 0) return originalFps;
    int? best;
    for (final format in availableFormats) {
      if (format.isAudioOnly) continue;
      final fps = format.fps;
      if (fps != null && fps > 0 && (best == null || fps > best)) {
        best = fps;
      }
    }
    return best;
  }

  DetectedOrientation get detectedOrientation =>
      detectMediaOrientation(resolvedWidth, resolvedHeight);

  bool get hasVideo =>
      availableFormats.isEmpty ||
      availableFormats.any((format) => !format.isAudioOnly);

  bool get hasAudio {
    if (audioTrackCount != null) return audioTrackCount! > 0;
    // Sin recuento explícito se asume que el contenido incluye audio.
    return true;
  }

  MediaFormatOption? _largestVideoFormat() {
    MediaFormatOption? best;
    var bestArea = -1;
    for (final format in availableFormats) {
      if (format.isAudioOnly) continue;
      final width = format.width ?? 0;
      final height = format.height ?? 0;
      final area = width * height;
      if (area > bestArea && height > 0) {
        best = format;
        bestArea = area;
      }
    }
    return best;
  }

  factory MediaMetadata.fromJson(Map<String, dynamic> json) {
    final rawFormats = json['formats'];
    final formats = <MediaFormatOption>[];
    if (rawFormats is List) {
      for (final item in rawFormats) {
        if (item is Map) {
          formats.add(
            MediaFormatOption.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    Duration? duration;
    final durationSeconds = json['duration_seconds'];
    if (durationSeconds is num && durationSeconds >= 0) {
      duration = Duration(milliseconds: (durationSeconds * 1000).round());
    } else {
      final durationMs = _asInt(json['duration_ms']);
      if (durationMs != null && durationMs >= 0) {
        duration = Duration(milliseconds: durationMs);
      }
    }

    return MediaMetadata(
      title: _asString(json['title']) ?? 'Contenido sin título',
      author: _asString(json['author']),
      sourceUrl: _asString(json['source_url']),
      duration: duration,
      thumbnailUrl: _asString(json['thumbnail_url']),
      platform: _asString(json['platform']),
      availableFormats: List.unmodifiable(formats),
      originalWidth: _asInt(json['original_width']),
      originalHeight: _asInt(json['original_height']),
      originalFps: _asInt(json['original_fps']),
      audioTrackCount: _asInt(json['audio_track_count']),
      originalCodec: _asString(json['original_codec']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'author': author,
    'source_url': sourceUrl,
    'duration_seconds': duration == null
        ? null
        : duration!.inMilliseconds / 1000,
    'thumbnail_url': thumbnailUrl,
    'platform': platform,
    'formats': availableFormats.map((format) => format.toJson()).toList(),
    'original_width': originalWidth,
    'original_height': originalHeight,
    'original_fps': originalFps,
    'audio_track_count': audioTrackCount,
    'original_codec': originalCodec,
  };
}

String? _asString(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  return null;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value);
  return null;
}
