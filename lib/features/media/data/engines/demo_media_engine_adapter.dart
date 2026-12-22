import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/entities/processing_task.dart';
import '../../domain/engines/media_engine_adapter.dart';

/// Motor de demostración: simula inspección y progreso sin descargar ni
/// transcodificar contenido real.
///
/// Permite probar toda la interfaz, el ciclo de vida de tareas y las alertas
/// de calidad en cualquier plataforma, incluida Web.
class DemoMediaEngineAdapter implements MediaEngineAdapter {
  DemoMediaEngineAdapter({
    this.inspectDelay = const Duration(milliseconds: 350),
    this.stepDelay = const Duration(milliseconds: 220),
  });

  final Duration inspectDelay;
  final Duration stepDelay;
  final Set<String> _cancelledTasks = <String>{};

  @override
  String get id => 'demo';

  @override
  String get name => 'Simulador local (demo)';

  @override
  MediaEngineKind get kind => MediaEngineKind.demo;

  @override
  bool get isDemo => true;

  @override
  EngineCapabilities get capabilities => const EngineCapabilities(
    supportsDependencyUpdate: false,
    runsLocally: true,
  );

  @override
  Future<MediaMetadata> inspect(Uri source) async {
    if (inspectDelay > Duration.zero) {
      await Future<void>.delayed(inspectDelay);
    }
    final host = source.host;
    final lastSegment = source.pathSegments.isNotEmpty
        ? source.pathSegments.last
        : '';
    final slug = lastSegment.replaceAll(RegExp(r'[-_]+'), ' ').trim();
    final title = slug.isEmpty
        ? 'Contenido de ejemplo'
        : 'Contenido de ejemplo: ${_capitalize(slug)}';

    return MediaMetadata(
      title: title,
      author: 'Autor de ejemplo · $host',
      sourceUrl: source.toString(),
      duration: const Duration(minutes: 3, seconds: 42),
      thumbnailUrl: null,
      platform: 'demo',
      availableFormats: const <MediaFormatOption>[
        MediaFormatOption(
          id: 'demo-video-720p',
          label: 'Video 720p',
          extension: 'mp4',
          width: 1280,
          height: 720,
          fps: 30,
        ),
        MediaFormatOption(
          id: 'demo-video-1080p',
          label: 'Video 1080p',
          extension: 'mp4',
          width: 1920,
          height: 1080,
          fps: 30,
        ),
        MediaFormatOption(
          id: 'demo-audio',
          label: 'Audio original',
          extension: 'm4a',
          isAudioOnly: true,
          bitrateKbps: 128,
        ),
      ],
    );
  }

  @override
  Stream<ProcessingEvent> process(ProcessingRequest request) async* {
    final taskId = request.taskId;
    _cancelledTasks.remove(taskId);

    yield const ProcessingProgress(
      status: ProcessingTaskStatus.analyzing,
      progress: 0.04,
      message: 'Validando enlace y metadatos (simulación)…',
    );
    await Future<void>.delayed(stepDelay);
    if (_cancelledTasks.contains(taskId)) return;

    yield ProcessingProgress(
      status: ProcessingTaskStatus.processing,
      progress: 0.12,
      message: 'Preparando salida ${request.export.summary}…',
    );

    const phases = <String>[
      'Resolviendo el formato de origen…',
      'Descargando contenido simulado…',
      'Decodificando pistas…',
      'Aplicando ajustes de salida…',
      'Codificando multimedia…',
      'Optimizando el archivo…',
      'Empaquetando el resultado…',
      'Verificando integridad simulada…',
    ];

    for (var index = 0; index < phases.length; index++) {
      await Future<void>.delayed(stepDelay);
      if (_cancelledTasks.contains(taskId)) return;
      final progress = 0.12 + ((index + 1) / phases.length) * 0.80;
      yield ProcessingProgress(
        status: ProcessingTaskStatus.processing,
        progress: progress.clamp(0.0, 1.0),
        message: phases[index],
      );
    }

    await Future<void>.delayed(stepDelay);
    if (_cancelledTasks.contains(taskId)) return;

    final fileName = request.export.fileNameFor(request.title);
    yield ProcessingCompleted(
      outputLocation: 'demo://resultados/$taskId/$fileName',
    );
  }

  @override
  Future<void> cancel(String taskId) async {
    _cancelledTasks.add(taskId);
  }

  @override
  Future<void> dispose() async {
    _cancelledTasks.clear();
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}

/// Alias de compatibilidad con el nombre anterior.
class DemoMediaProcessingBackend extends DemoMediaEngineAdapter {
  DemoMediaProcessingBackend({super.inspectDelay, super.stepDelay});
}
