import 'dart:async';

import 'package:open_mux/features/hardware/domain/entities/hardware_profile.dart';
import 'package:open_mux/features/media/domain/entities/media_metadata.dart';
import 'package:open_mux/features/media/domain/entities/processing_request.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/hardware/domain/services/hardware_capability_service.dart';
import 'package:open_mux/features/settings/domain/entities/dependency_install.dart';
import 'package:open_mux/features/settings/domain/services/dependency_installer.dart';
import 'package:open_mux/platform/clipboard/clipboard_gateway_base.dart';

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

/// Instalador de dependencias controlable para pruebas de fallback/descarga.
class FakeDependencyInstaller implements DependencyInstaller {
  FakeDependencyInstaller({
    this.supported = true,
    this.failOnInstall = false,
    this.failureMessage = 'Fallo simulado de descarga.',
    Set<String>? preinstalled,
  }) : installed = <String>{...?preinstalled};

  bool supported;
  bool failOnInstall;
  String failureMessage;
  final Set<String> installed;
  final List<List<String>> requests = <List<String>>[];
  final List<String> resolved = <String>[];
  int installCalls = 0;
  bool disposed = false;

  @override
  bool get isSupported => supported;

  @override
  Future<bool> isInstalled(String dependencyId) async =>
      installed.contains(dependencyId);

  @override
  Future<String> resolveExecutable(String dependencyId) async {
    resolved.add(dependencyId);
    return installed.contains(dependencyId)
        ? 'C:/datos-openmux/bin/$dependencyId'
        : dependencyId;
  }

  @override
  Future<DependencyInstallResult> install({
    required List<String> dependencyIds,
    void Function(DependencyInstallProgress progress)? onProgress,
  }) async {
    installCalls++;
    requests.add(List<String>.from(dependencyIds));
    if (!isSupported) {
      return const DependencyInstallResult(
        success: false,
        message: UnsupportedDependencyInstaller.unsupportedMessage,
      );
    }
    for (var index = 0; index < dependencyIds.length; index++) {
      final id = dependencyIds[index];
      onProgress?.call(
        DependencyInstallProgress(
          dependencyId: id,
          phase: DependencyInstallPhase.downloading,
          fraction: (index + 0.5) / dependencyIds.length,
          message: 'Descargando $id…',
          receivedBytes: 50,
          totalBytes: 100,
        ),
      );
    }
    if (failOnInstall) {
      return DependencyInstallResult(
        success: false,
        message: failureMessage,
      );
    }
    installed.addAll(dependencyIds);
    onProgress?.call(
      DependencyInstallProgress(
        dependencyId: dependencyIds.isEmpty ? 'dependencies' : dependencyIds.last,
        phase: DependencyInstallPhase.completed,
        fraction: 1,
        message: 'Dependencias instaladas y verificadas.',
      ),
    );
    return DependencyInstallResult(
      success: true,
      message: 'Dependencias instaladas y verificadas.',
      installedPaths: <String, String>{
        for (final id in dependencyIds)
          id: 'C:/datos-openmux/bin/$id',
      },
    );
  }
}

/// Portapapeles en memoria para pruebas de detección al abrir y pegado.
class FakeClipboardGateway implements ClipboardGateway {
  FakeClipboardGateway({this.text});

  String? text;
  bool throwOnRead = false;
  final List<String> written = <String>[];
  int readCalls = 0;

  @override
  Future<String?> readText() async {
    readCalls++;
    if (throwOnRead) {
      throw StateError('Permiso de portapapeles denegado.');
    }
    return text;
  }

  @override
  Future<void> writeText(String value) async {
    written.add(value);
    text = value;
  }
}
