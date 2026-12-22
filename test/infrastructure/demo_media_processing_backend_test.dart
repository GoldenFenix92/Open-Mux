import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/processing_request.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/media/domain/services/url_validator.dart';
import 'package:open_mux/features/media/data/engines/demo_media_engine_adapter.dart';

void main() {
  ProcessingRequest buildRequest(String taskId) {
    const export = VideoExportConfiguration(
      container: VideoContainer.mp4,
      codec: VideoCodec.h264,
      resolution: QualityOptionFixtures.res720p,
      frameRate: QualityOptionFixtures.fps30,
    );
    return ProcessingRequest(
      taskId: taskId,
      sourceUrl: 'https://example.com/video-demo',
      title: 'Video de prueba',
      export: export,
    );
  }

  test('es un backend demo con nombre visible', () {
    final backend = DemoMediaProcessingBackend();
    expect(backend.isDemo, isTrue);
    expect(backend.name, contains('demo'));
  });

  test('inspect devuelve metadatos sintéticos coherentes con la URL', () async {
    final backend = DemoMediaProcessingBackend(inspectDelay: Duration.zero);
    final uri = const UrlValidator()
        .validate('https://example.com/mi-video-interesante')
        .uri!;

    final metadata = await backend.inspect(uri);
    expect(metadata.title, contains('Mi video interesante'));
    expect(metadata.author, contains('example.com'));
    expect(metadata.sourceUrl, uri.toString());
    expect(metadata.duration, const Duration(minutes: 3, seconds: 42));
    expect(metadata.platform, 'demo');
    expect(metadata.availableFormats, isNotEmpty);
    expect(
      metadata.availableFormats.any((format) => format.isAudioOnly),
      isTrue,
    );
  });

  test('inspect sin segmentos de ruta usa un título por defecto', () async {
    final backend = DemoMediaProcessingBackend(inspectDelay: Duration.zero);
    final metadata = await backend.inspect(Uri.parse('https://example.com/'));
    expect(metadata.title, 'Contenido de ejemplo');
  });

  test('process emite analyzing, progreso creciente y completed', () async {
    final backend = DemoMediaProcessingBackend(
      inspectDelay: Duration.zero,
      stepDelay: Duration.zero,
    );
    final request = buildRequest('task-demo-1');

    final events = await backend.process(request).toList();
    expect(events.length, greaterThan(3));

    final first = events.first;
    expect(first, isA<ProcessingProgress>());
    expect((first as ProcessingProgress).status, ProcessingTaskStatus.analyzing);

    final progressEvents = events.whereType<ProcessingProgress>().toList();
    expect(progressEvents.length, events.length - 1);
    expect(
      progressEvents.any(
        (event) => event.status == ProcessingTaskStatus.processing,
      ),
      isTrue,
    );

    var lastProgress = 0.0;
    for (final event in progressEvents) {
      expect(event.progress, inInclusiveRange(0.0, 1.0));
      expect(event.progress, greaterThanOrEqualTo(lastProgress));
      lastProgress = event.progress;
    }

    final completed = events.last;
    expect(completed, isA<ProcessingCompleted>());
    final location = (completed as ProcessingCompleted).outputLocation;
    expect(location, startsWith('demo://resultados/task-demo-1/'));
    expect(location, endsWith('.mp4'));
    expect(location, contains('video_de_prueba'));
  });

  test('cancel detiene la emisión antes de completar', () async {
    final backend = DemoMediaProcessingBackend(
      inspectDelay: Duration.zero,
      stepDelay: const Duration(milliseconds: 40),
    );
    final request = buildRequest('task-demo-cancel');
    final received = <ProcessingEvent>[];
    final completer = Completer<void>();
    late final StreamSubscription<ProcessingEvent> subscription;

    subscription = backend.process(request).listen(
      (event) {
        received.add(event);
        if (event is ProcessingProgress &&
            event.status == ProcessingTaskStatus.analyzing) {
          unawaited(backend.cancel(request.taskId));
        }
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
    );
    addTearDown(() async {
      await subscription.cancel();
      await backend.dispose();
    });

    await completer.future.timeout(const Duration(seconds: 3));
    expect(received.whereType<ProcessingCompleted>(), isEmpty);
    expect(received.length, 1);
  });

  test('dispose limpia el estado de cancelación', () async {
    final backend = DemoMediaProcessingBackend(
      inspectDelay: Duration.zero,
      stepDelay: Duration.zero,
    );
    await backend.cancel('task-x');
    await backend.dispose();
    final events = await backend.process(buildRequest('task-x')).toList();
    expect(events.last, isA<ProcessingCompleted>());
  });
}

/// Opciones del catálogo usadas solo en pruebas.
abstract final class QualityOptionFixtures {
  static const res720p = QualityOption(
    id: '720p',
    label: '720p',
    description: 'HD',
    dimension: QualityDimension.videoResolution,
    width: 1280,
    height: 720,
  );

  static const fps30 = QualityOption(
    id: '30fps',
    label: '30 fps',
    description: '30 fps',
    dimension: QualityDimension.frameRate,
    fps: 30,
  );
}
