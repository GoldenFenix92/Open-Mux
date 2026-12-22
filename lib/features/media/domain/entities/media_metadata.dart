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
  });

  final String title;
  final String? author;
  final String? sourceUrl;
  final Duration? duration;
  final String? thumbnailUrl;
  final String? platform;
  final List<MediaFormatOption> availableFormats;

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
