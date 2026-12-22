import 'package:web/web.dart' as web;

import '../../domain/entities/hardware_profile.dart';
import '../../domain/services/hardware_capability_policy.dart';
import '../../domain/services/hardware_capability_service.dart';

/// Adaptador Web de [HardwareCapabilityService].
///
/// Solo usa señales expuestas por el navegador y aplica un perfil conservador:
/// - `navigator.hardwareConcurrency`
/// - `navigator.deviceMemory` (si existe; suele estar limitado a 8 GB)
/// - tamaño de ventana y `devicePixelRatio`
/// - capacidades de medios (`MediaRecorder`, `MediaSource`, `HTMLVideoElement`)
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

    final capabilities = _probeMediaCapabilities();
    final hasMediaRecording =
        capabilities.any((capability) => capability.startsWith('MediaRecorder:'));
    final hasMediaSource =
        capabilities.any((capability) => capability.startsWith('MediaSource:'));

    final level = HardwareCapabilityPolicy.classifyWeb(
      hardwareConcurrency: cores,
      deviceMemoryGb: deviceMemoryGb,
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
      hasMediaRecording: hasMediaRecording,
      hasMediaSource: hasMediaSource,
    );

    final notes = <String>[
      'Perfil web conservador: el nivel máximo es Alto porque el navegador comparte CPU y memoria con la pestaña y no expone RAM libre real.',
      if (deviceMemoryGb == null)
        'navigator.deviceMemory no está expuesto por este navegador; se asumió 4 GB para el cálculo conservador.'
      else
        'navigator.deviceMemory reporta ${deviceMemoryGb.toStringAsFixed(1)} GB (valor aproximado y limitado por el navegador).',
      if (capabilities.isEmpty)
        'El navegador no reportó capacidades de medios nativas (MediaRecorder/MediaSource); el renderizado local sería muy limitado.'
      else
        'Se detectaron ${capabilities.length} capacidades de medios nativas en el navegador.',
      'El procesamiento real en Web requiere un worker externo: el navegador no puede ejecutar binarios nativos como FFmpeg o yt-dlp.',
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
      mediaCapabilities: List.unmodifiable(capabilities),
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
