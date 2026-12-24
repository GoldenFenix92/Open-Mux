import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../domain/entities/hardware_profile.dart';
import '../domain/services/hardware_capability_policy.dart';
import '../domain/services/hardware_capability_service.dart';

/// Adaptador Web de [HardwareCapabilityService].
///
/// Usa señales del navegador y sondas reales de códecs:
/// - `navigator.hardwareConcurrency` y `navigator.deviceMemory`
/// - tamaño de ventana y `devicePixelRatio`
/// - `MediaRecorder`, `MediaSource`, `HTMLMediaElement`
/// - `navigator.mediaCapabilities.decodingInfo()` para H.264, VP9, AV1,
///   AAC, MP3 y Opus (con fallback a `MediaSource.isTypeSupported`).
class WebHardwareCapabilityService implements HardwareCapabilityService {
  const WebHardwareCapabilityService();

  @override
  Future<HardwareProfile> analyze() async {
    final navigator = web.window.navigator;
    final cores = _readHardwareConcurrency(navigator);
    final deviceMemoryGb = _tryReadDeviceMemory(navigator);
    final viewportWidth = _safeReadInt(() => web.window.innerWidth);
    final viewportHeight = _safeReadInt(() => web.window.innerHeight);
    final devicePixelRatio = _safeReadDouble(() => web.window.devicePixelRatio);

    final baseCapabilities = _probeMediaCapabilities();
    final hasMediaRecording = baseCapabilities.any(
      (capability) => capability.startsWith('MediaRecorder:'),
    );
    final hasMediaSource = baseCapabilities.any(
      (capability) => capability.startsWith('MediaSource:'),
    );

    var level = HardwareCapabilityPolicy.classifyWeb(
      hardwareConcurrency: cores,
      deviceMemoryGb: deviceMemoryGb,
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
      hasMediaRecording: hasMediaRecording,
      hasMediaSource: hasMediaSource,
    );

    final codecProbe = await _probeCodecs(navigator, baseCapabilities);
    level = HardwareCapabilityPolicy.adjustForCodecs(
      level: level,
      codecsProbed: codecProbe.probed,
      supportedVideoCodecs: codecProbe.videoCodecs,
    );

    final notes = <String>[
      'Perfil web conservador: el nivel máximo es Alto porque el navegador comparte CPU y memoria con la pestaña y no expone RAM libre real.',
      if (deviceMemoryGb == null)
        'navigator.deviceMemory no está expuesto por este navegador; se asumió 4 GB para el cálculo conservador.'
      else
        'navigator.deviceMemory reporta ${deviceMemoryGb.toStringAsFixed(1)} GB (valor aproximado y limitado por el navegador).',
      if (codecProbe.probed)
        'Sonda de códecs (MediaCapabilities/MediaSource): video [${codecProbe.videoCodecs.join(', ')}]; audio [${codecProbe.audioCodecs.join(', ')}].'
      else
        'El navegador no permitió ejecutar la sonda de códecs; las advertencias de códec se basan solo en el contenedor.',
      if (codecProbe.videoCodecs.isEmpty && codecProbe.probed)
        'No se detectó decodificación de video en el navegador; se degradó un nivel de capacidad por seguridad.',
      'El procesamiento real en Web requiere un worker externo o Cobalt: el navegador no puede ejecutar binarios nativos como FFmpeg o yt-dlp.',
    ];

    return HardwareProfile(
      platformKind: HardwarePlatformKind.web,
      level: level,
      cpuCores: cores,
      totalMemoryMb: deviceMemoryGb == null
          ? null
          : (deviceMemoryGb * 1024).round(),
      availableMemoryMb: null,
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
      devicePixelRatio: devicePixelRatio,
      operatingSystem: 'Navegador web',
      mediaCapabilities: List.unmodifiable(codecProbe.capabilities),
      supportedVideoCodecs: List.unmodifiable(codecProbe.videoCodecs),
      supportedAudioCodecs: List.unmodifiable(codecProbe.audioCodecs),
      codecsProbed: codecProbe.probed,
      notes: List.unmodifiable(notes),
    );
  }

  static int _readHardwareConcurrency(web.Navigator navigator) {
    try {
      final value = navigator.hardwareConcurrency;
      return value < 1 ? 1 : value;
    } catch (_) {
      return 1;
    }
  }

  static double? _tryReadDeviceMemory(web.Navigator navigator) {
    try {
      final value = navigator.deviceMemory;
      if (value.isFinite && value > 0) return value;
    } catch (_) {
      // La propiedad no existe en este navegador (Firefox/Safari, por ejemplo).
    }
    return null;
  }

  static List<String> _probeMediaCapabilities() {
    final capabilities = <String>[];

    void probe(String label, bool Function() check) {
      try {
        if (check()) capabilities.add(label);
      } catch (_) {
        // Algunas APIs pueden no existir o lanzar en navegadores antiguos.
      }
    }

    probe(
      'MediaRecorder: video/webm;codecs=vp9,opus',
      () => web.MediaRecorder.isTypeSupported('video/webm;codecs=vp9,opus'),
    );
    probe(
      'MediaRecorder: video/webm;codecs=vp8,opus',
      () => web.MediaRecorder.isTypeSupported('video/webm;codecs=vp8,opus'),
    );
    probe(
      'MediaRecorder: video/mp4;codecs=avc1.42E01E,mp4a.40.2',
      () => web.MediaRecorder.isTypeSupported(
        'video/mp4;codecs=avc1.42E01E,mp4a.40.2',
      ),
    );
    probe(
      'MediaRecorder: audio/mpeg',
      () => web.MediaRecorder.isTypeSupported('audio/mpeg'),
    );
    probe(
      'MediaSource: video/mp4;codecs="avc1.42E01E,mp4a.40.2"',
      () => web.MediaSource.isTypeSupported(
        'video/mp4;codecs="avc1.42E01E,mp4a.40.2"',
      ),
    );
    probe(
      'MediaSource: video/webm;codecs="vp9,opus"',
      () => web.MediaSource.isTypeSupported('video/webm;codecs="vp9,opus"'),
    );

    try {
      final video = web.HTMLVideoElement();
      bool canPlay(String type) => video.canPlayType(type).isNotEmpty;
      probe(
        'HTMLVideo: video/mp4; codecs="avc1.42E01E, mp4a.40.2"',
        () => canPlay('video/mp4; codecs="avc1.42E01E, mp4a.40.2"'),
      );
      probe(
        'HTMLVideo: video/webm; codecs="vp9, opus"',
        () => canPlay('video/webm; codecs="vp9, opus"'),
      );
    } catch (_) {
      // Sin elemento <video> disponible: se omite esta sonda.
    }

    return capabilities;
  }

  static Future<_CodecProbeResult> _probeCodecs(
    web.Navigator navigator,
    List<String> baseCapabilities,
  ) async {
    final capabilities = List<String>.from(baseCapabilities);
    final videoCodecs = <String>[];
    final audioCodecs = <String>[];
    var probed = false;

    bool? lastFallbackResult;

    Future<bool?> mediaCapabilitiesProbe({
      required bool video,
      required String contentType,
    }) async {
      try {
        final config = video
            ? web.MediaDecodingConfiguration(
                type: 'file',
                video: web.VideoConfiguration(
                  contentType: contentType,
                  width: 1920,
                  height: 1080,
                  bitrate: 4000000,
                  framerate: 30,
                ),
              )
            : web.MediaDecodingConfiguration(
                type: 'file',
                audio: web.AudioConfiguration(
                  contentType: contentType,
                  channels: '2',
                  bitrate: 192000,
                  samplerate: 48000,
                ),
              );
        final info = await navigator.mediaCapabilities
            .decodingInfo(config)
            .toDart;
        return info.supported;
      } catch (_) {
        return null;
      }
    }

    bool? fallbackProbe(String contentType) {
      try {
        if (web.MediaSource.isTypeSupported(contentType)) return true;
      } catch (_) {}
      try {
        if (contentType.startsWith('video/')) {
          final element = web.HTMLVideoElement();
          return element.canPlayType(contentType).isNotEmpty;
        }
        final audio = web.HTMLAudioElement();
        return audio.canPlayType(contentType).isNotEmpty;
      } catch (_) {
        return null;
      }
    }

    Future<void> probeCodec({
      required String id,
      required String label,
      required bool video,
      required String contentType,
      String? fallbackType,
    }) async {
      final fromApi = await mediaCapabilitiesProbe(
        video: video,
        contentType: contentType,
      );
      var supported = fromApi;
      supported ??= fallbackProbe(fallbackType ?? contentType);
      lastFallbackResult = supported;
      if (supported == null) return;
      probed = true;
      if (supported) {
        if (video) {
          videoCodecs.add(id);
        } else {
          audioCodecs.add(id);
        }
        final labelText = 'Códec ${video ? 'video' : 'audio'}: $label';
        if (!capabilities.contains(labelText)) capabilities.add(labelText);
      }
    }

    await probeCodec(
      id: 'h264',
      label: 'H.264/AVC',
      video: true,
      contentType: 'video/mp4; codecs="avc1.42E01E"',
    );
    await probeCodec(
      id: 'vp9',
      label: 'VP9',
      video: true,
      contentType: 'video/webm; codecs="vp9"',
    );
    await probeCodec(
      id: 'av1',
      label: 'AV1',
      video: true,
      contentType: 'video/mp4; codecs="av01.0.05M.08"',
      fallbackType: 'video/mp4; codecs="av01.0.05M.08"',
    );
    await probeCodec(
      id: 'mp3',
      label: 'MP3',
      video: false,
      contentType: 'audio/mpeg',
    );
    await probeCodec(
      id: 'aac',
      label: 'AAC (M4A)',
      video: false,
      contentType: 'audio/mp4; codecs="mp4a.40.2"',
    );
    await probeCodec(
      id: 'opus',
      label: 'Opus',
      video: false,
      contentType: 'audio/webm; codecs="opus"',
      fallbackType: 'audio/ogg; codecs="opus"',
    );

    // Si la API lanzó y el fallback tampoco respondió, `probed` sigue false.
    return _CodecProbeResult(
      videoCodecs: videoCodecs,
      audioCodecs: audioCodecs,
      capabilities: capabilities,
      probed: probed || lastFallbackResult != null,
    );
  }

  static int _safeReadInt(int Function() read) {
    try {
      return read();
    } catch (_) {
      return 0;
    }
  }

  static double? _safeReadDouble(double Function() read) {
    try {
      return read();
    } catch (_) {
      return null;
    }
  }
}

class _CodecProbeResult {
  const _CodecProbeResult({
    required this.videoCodecs,
    required this.audioCodecs,
    required this.capabilities,
    required this.probed,
  });

  final List<String> videoCodecs;
  final List<String> audioCodecs;
  final List<String> capabilities;
  final bool probed;
}
