import 'dart:async';

import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/processing_request.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/hardware/domain/services/hardware_capability_service.dart';

/// Servicio de hardware que devuelve siempre un perfil fijo.
class FixedHardwareService implements HardwareCapabilityService {
  FixedHardwareService(this.profile);

  final HardwareProfile profile;
  Object? error;
  int analyzeCalls = 0;

  @override
  Future<HardwareProfile> analyze() async {
    analyzeCalls++;
    if (error != null) throw error!;
    return profile;
  }
}

/// Perfil de escritorio/móvil de prueba con recursos coherentes con [level].
HardwareProfile ioProfile(
  HardwareCapabilityLevel level, {
  HardwarePlatformKind kind = HardwarePlatformKind.desktop,
  int? cpuCores,
  int? totalMemoryMb,
  int? availableMemoryMb,
}) {
  final cores = cpuCores ??
      switch (level) {
        HardwareCapabilityLevel.low => 2,
        HardwareCapabilityLevel.medium => 4,
        HardwareCapabilityLevel.high => 8,
        HardwareCapabilityLevel.extreme => 16,
      };
  final total = totalMemoryMb ??
      switch (level) {
        HardwareCapabilityLevel.low => 4096,
        HardwareCapabilityLevel.medium => 8192,
        HardwareCapabilityLevel.high => 16384,
        HardwareCapabilityLevel.extreme => 32768,
      };
  return HardwareProfile(
    platformKind: kind,
    level: level,
    cpuCores: cores,
    totalMemoryMb: total,
    availableMemoryMb: availableMemoryMb ?? (total ~/ 2),
    operatingSystem: kind == HardwarePlatformKind.mobile ? 'android' : 'windows',
    architecture: 'x64',
  );
}

/// Perfil Web de prueba.
HardwareProfile webProfile(
  HardwareCapabilityLevel level, {
  int? cpuCores,
  double deviceMemoryGb = 8,
  int viewportWidth = 1440,
  int viewportHeight = 900,
  List<String> mediaCapabilities = const <String>[
    'MediaRecorder: video/webm;codecs=vp9,opus',
    'MediaSource: video/webm;codecs="vp9,opus"',
    'HTMLVideo: video/webm; codecs="vp9, opus"',
  ],
}) {
  return HardwareProfile(
    platformKind: HardwarePlatformKind.web,
    level: level,
    cpuCores: cpuCores ?? (level == HardwareCapabilityLevel.low ? 2 : 8),
    totalMemoryMb: (deviceMemoryGb * 1024).round(),
    viewportWidth: viewportWidth,
    viewportHeight: viewportHeight,
    devicePixelRatio: 1.5,
    operatingSystem: 'Navegador web',
    mediaCapabilities: mediaCapabilities,
    notes: const <String>['Perfil web de prueba.'],
  );
}

/// Backend controlable desde pruebas: inspect configurable y stream manual.
class FakeMediaBackend implements MediaEngineAdapter {
  FakeMediaBackend({
    this.metadata,
    this.isDemo = false,
    this.inspectError,
    this.id = 'test',
    this.kind = MediaEngineKind.worker,
  });

  @override
  final String id;

  @override
  final MediaEngineKind kind;

  @override
  String get name => isDemo ? 'Simulador de prueba' : 'Worker de prueba';

  @override
  EngineCapabilities get capabilities => const EngineCapabilities();

  @override
  final bool isDemo;

  MediaMetadata? metadata;
  Object? inspectError;
  Completer<MediaMetadata>? inspectCompleter;
  final List<ProcessingRequest> requests = <ProcessingRequest>[];
  final List<StreamController<ProcessingEvent>> controllers =
      <StreamController<ProcessingEvent>>[];
  final List<String> cancelledTaskIds = <String>[];
  bool disposed = false;

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    final completer = inspectCompleter;
    if (completer != null) return completer.future;
    final error = inspectError;
    if (error != null) throw error;
    return metadata ??
        MediaMetadata(
          title: 'Contenido de prueba',
          author: 'Autor de prueba',
          sourceUrl: source.toString(),
          duration: const Duration(seconds: 90),
          platform: 'demo',
          availableFormats: const <MediaFormatOption>[
            MediaFormatOption(
              id: 'mp4-720',
              label: 'Video 720p',
              extension: 'mp4',
              width: 1280,
              height: 720,
              fps: 30,
            ),
          ],
        );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) {
    requests.add(request);
    final controller = StreamController<ProcessingEvent>();
    controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> cancel(String taskId) async {
    cancelledTaskIds.add(taskId);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    for (final controller in controllers) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }
}
