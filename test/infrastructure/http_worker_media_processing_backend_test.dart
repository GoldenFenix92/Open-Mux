import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/processing_request.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';
import 'package:open_mux/features/media/domain/errors/engine_exception.dart';
import 'package:open_mux/features/media/domain/engines/media_engine_adapter.dart';
import 'package:open_mux/features/media/data/engines/http_worker_media_engine_adapter.dart';

ProcessingRequest buildRequest(String taskId) {
  const export = VideoExportConfiguration(
    container: VideoContainer.mp4,
    codec: VideoCodec.h264,
    resolution: QualityOption(
      id: '1080p',
      label: '1080p',
      description: 'Full HD',
      dimension: QualityDimension.videoResolution,
      width: 1920,
      height: 1080,
    ),
    frameRate: QualityOption(
      id: '30fps',
      label: '30 fps',
      description: '30 fps',
      dimension: QualityDimension.frameRate,
      fps: 30,
    ),
  );
  return ProcessingRequest(
    taskId: taskId,
    sourceUrl: 'https://example.com/video',
    title: 'Video de prueba',
    export: export,
  );
}

void main() {
  group('HttpWorkerMediaProcessingBackend', () {
    test('expone nombre del host y tipo worker', () {
      final backend = HttpWorkerMediaProcessingBackend(
        baseUri: Uri.parse('https://worker.example.com/api'),
        client: MockClient((request) async => http.Response('{}', 200)),
      );
      addTearDown(backend.dispose);
      expect(backend.kind, MediaEngineKind.worker);
      expect(backend.name, contains('worker.example.com'));
    });

    test('normaliza la URL base y rechaza URLs inválidas', () {
      expect(
        () => HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('ftp://worker.example.com'),
        ),
        throwsArgumentError,
      );
      expect(
        () => HttpWorkerMediaProcessingBackend(baseUri: Uri.parse('/relativa')),
        throwsArgumentError,
      );
    });

    test('inspect hace POST v1/inspect y parsea los metadatos', () async {
      late http.Request captured;
      final backend = HttpWorkerMediaProcessingBackend(
        baseUri: Uri.parse('https://worker.example.com/base'),
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(<String, Object?>{
              'title': 'Video remoto',
              'author': 'Canal',
              'source_url': 'https://example.com/video',
              'duration_seconds': 125.5,
              'thumbnail_url': 'https://img.example.com/t.jpg',
              'platform': 'generic',
              'formats': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 'f1',
                  'label': '1080p',
                  'extension': 'mp4',
                  'kind': 'video',
                  'width': 1920,
                  'height': 1080,
                  'fps': 30,
                },
                <String, Object?>{
                  'id': 'f2',
                  'label': 'Audio',
                  'extension': 'm4a',
                  'kind': 'audio',
                  'bitrate_kbps': 128,
                },
              ],
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(backend.dispose);

      final metadata = await backend.inspect(
        Uri.parse('https://example.com/video'),
      );

      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://worker.example.com/base/v1/inspect',
      );
      expect(captured.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode(captured.body), <String, Object?>{
        'url': 'https://example.com/video',
      });
      expect(metadata.title, 'Video remoto');
      expect(metadata.author, 'Canal');
      expect(metadata.duration, const Duration(milliseconds: 125500));
      expect(metadata.platform, 'generic');
      expect(metadata.availableFormats.length, 2);
      expect(metadata.availableFormats[0].width, 1920);
      expect(metadata.availableFormats[1].isAudioOnly, isTrue);
      expect(metadata.availableFormats[1].bitrateKbps, 128);
    });

    test(
      'inspect convierte errores HTTP en BackendException legible',
      () async {
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          client: MockClient(
            (request) async => http.Response(
              jsonEncode(<String, Object?>{'error': 'Plataforma no soportada'}),
              422,
            ),
          ),
        );
        addTearDown(backend.dispose);

        await expectLater(
          backend.inspect(Uri.parse('https://example.com/video')),
          throwsA(
            isA<BackendException>()
                .having((e) => e.message, 'message', 'Plataforma no soportada')
                .having((e) => e.code, 'code', 'http_422'),
          ),
        );
      },
    );

    test('inspect rechaza JSON inválido en respuesta exitosa', () async {
      final backend = HttpWorkerMediaProcessingBackend(
        baseUri: Uri.parse('https://worker.example.com'),
        client: MockClient((request) async => http.Response('no-es-json', 200)),
      );
      addTearDown(backend.dispose);

      await expectLater(
        backend.inspect(Uri.parse('https://example.com/video')),
        throwsA(isA<BackendException>()),
      );
    });

    test(
      'process crea el trabajo, hace polling y emite progreso hasta completar',
      () async {
        var statusCalls = 0;
        final requests = <http.Request>[];
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com/'),
          pollInterval: Duration.zero,
          client: MockClient((request) async {
            requests.add(request);
            if (request.method == 'POST' &&
                request.url.path.endsWith('/v1/jobs')) {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              expect(body['task_id'], 'task-http-1');
              expect(body['export'], <String, Object?>{
                'kind': 'video',
                'container': 'mp4',
                'video_codec': 'h264',
                'resolution': '1080p',
                'width': 1920,
                'height': 1080,
                'fps': 30,
                'orientation': 'original',
                'source_width': null,
                'source_height': null,
              });
              expect(
                body['output_filename'],
                'video_de_prueba_1080p_30fps_h264.mp4',
              );
              return http.Response(
                jsonEncode(<String, Object?>{
                  'job_id': 'job-abc',
                  'status': 'queued',
                  'progress': 0.0,
                  'message': 'En cola',
                }),
                201,
              );
            }
            if (request.method == 'GET' &&
                request.url.path.endsWith('/v1/jobs/job-abc')) {
              statusCalls++;
              return switch (statusCalls) {
                1 => http.Response(
                  jsonEncode(<String, Object?>{
                    'status': 'analyzing',
                    'progress': 0.1,
                    'message': 'Analizando',
                  }),
                  200,
                ),
                2 => http.Response(
                  jsonEncode(<String, Object?>{
                    'status': 'processing',
                    'progress': 0.65,
                    'message': 'Codificando',
                  }),
                  200,
                ),
                _ => http.Response(
                  jsonEncode(<String, Object?>{
                    'status': 'completed',
                    'progress': 1.0,
                    'output_url': '/downloads/job-abc.mp4',
                  }),
                  200,
                ),
              };
            }
            return http.Response('No encontrado', 404);
          }),
        );
        addTearDown(backend.dispose);

        final events = await backend
            .process(buildRequest('task-http-1'))
            .toList();

        expect(statusCalls, 3);
        expect(requests.first.method, 'POST');
        expect(requests.first.url.path, '/v1/jobs');
        expect(requests.where((r) => r.method == 'GET').length, 3);

        final progress = events.whereType<ProcessingProgress>().toList();
        // Evento inicial + sondeos analyzing y processing; completed no es progreso.
        expect(progress, hasLength(3));
        expect(progress.first.status, ProcessingTaskStatus.analyzing);
        expect(progress[1].status, ProcessingTaskStatus.analyzing);
        expect(progress[1].message, 'Analizando');
        expect(progress[2].status, ProcessingTaskStatus.processing);
        expect(progress[2].progress, 0.65);
        expect(progress[2].message, 'Codificando');

        final completed = events.last;
        expect(completed, isA<ProcessingCompleted>());
        expect(
          (completed as ProcessingCompleted).outputLocation,
          'https://worker.example.com/downloads/job-abc.mp4',
        );
      },
    );

    test(
      'process emite ProcessingFailed si el trabajo falla en el worker',
      () async {
        var statusCalls = 0;
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          pollInterval: Duration.zero,
          client: MockClient((request) async {
            if (request.method == 'POST') {
              return http.Response(
                jsonEncode(<String, Object?>{'job_id': 'job-fail'}),
                200,
              );
            }
            statusCalls++;
            return http.Response(
              jsonEncode(<String, Object?>{
                'status': 'failed',
                'progress': 0.3,
                'error': <String, Object?>{
                  'message': 'FFmpeg no pudo codificar el archivo.',
                },
              }),
              200,
            );
          }),
        );
        addTearDown(backend.dispose);

        final events = await backend
            .process(buildRequest('task-http-fail'))
            .toList();
        expect(statusCalls, 1);
        expect(events.last, isA<ProcessingFailed>());
        final failed = events.last as ProcessingFailed;
        expect(failed.message, 'FFmpeg no pudo codificar el archivo.');
      },
    );

    test(
      'process emite ProcessingFailed si el POST inicial es rechazado',
      () async {
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          pollInterval: Duration.zero,
          client: MockClient(
            (request) async => http.Response(
              jsonEncode(<String, Object?>{'detail': 'URL no permitida'}),
              400,
            ),
          ),
        );
        addTearDown(backend.dispose);

        final events = await backend.process(buildRequest('task-bad')).toList();
        expect(events, hasLength(1));
        expect(events.single, isA<ProcessingFailed>());
        final failed = events.single as ProcessingFailed;
        expect(failed.message, 'URL no permitida');
        expect(failed.code, 'http_400');
      },
    );

    test(
      'process falla legiblemente si el worker no devuelve job_id',
      () async {
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          pollInterval: Duration.zero,
          client: MockClient(
            (request) async => http.Response(
              jsonEncode(<String, Object?>{'status': 'queued'}),
              200,
            ),
          ),
        );
        addTearDown(backend.dispose);

        final events = await backend
            .process(buildRequest('task-no-id'))
            .toList();
        expect(events, hasLength(1));
        expect(events.single, isA<ProcessingFailed>());
        expect((events.single as ProcessingFailed).message, contains('job_id'));
      },
    );

    test(
      'cancel registra la cancelación y llama DELETE al trabajo activo',
      () async {
        final deletedPaths = <String>[];
        var getCalls = 0;
        final gate = Completer<void>();
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          pollInterval: const Duration(milliseconds: 20),
          client: MockClient((request) async {
            if (request.method == 'POST') {
              return http.Response(
                jsonEncode(<String, Object?>{'job_id': 'job-cancel'}),
                200,
              );
            }
            if (request.method == 'DELETE') {
              deletedPaths.add(request.url.path);
              return http.Response('', 204);
            }
            getCalls++;
            if (getCalls == 1) {
              await gate.future;
            }
            return http.Response(
              jsonEncode(<String, Object?>{
                'status': 'processing',
                'progress': 0.5,
                'message': 'Procesando',
              }),
              200,
            );
          }),
        );
        addTearDown(() async {
          if (!gate.isCompleted) gate.complete();
          await backend.dispose();
        });

        final received = <ProcessingEvent>[];
        final done = Completer<void>();
        final subscription = backend
            .process(buildRequest('task-cancel'))
            .listen(
              (event) {
                received.add(event);
                if (event is ProcessingProgress &&
                    event.status == ProcessingTaskStatus.processing) {
                  unawaited(backend.cancel('task-cancel'));
                }
              },
              onDone: () {
                if (!done.isCompleted) done.complete();
              },
            );
        addTearDown(() async {
          if (!gate.isCompleted) gate.complete();
          await subscription.cancel();
        });

        // Tras el primer sondeo (bloqueado), se libera la puerta para poder
        // cancelar durante el procesamiento.
        gate.complete();
        await done.future.timeout(const Duration(seconds: 3));
        await pumpEventQueue();

        expect(deletedPaths, <String>['/v1/jobs/job-cancel']);
        expect(received.whereType<ProcessingCompleted>(), isEmpty);
        expect(
          received.whereType<ProcessingProgress>().last.status,
          ProcessingTaskStatus.processing,
        );
      },
    );

    test(
      'cancel antes de iniciar evita emitir eventos de finalización',
      () async {
        final backend = HttpWorkerMediaProcessingBackend(
          baseUri: Uri.parse('https://worker.example.com'),
          pollInterval: Duration.zero,
          client: MockClient((request) async {
            if (request.method == 'POST') {
              return http.Response(
                jsonEncode(<String, Object?>{'job_id': 'job-pre-cancel'}),
                200,
              );
            }
            return http.Response(
              jsonEncode(<String, Object?>{'status': 'completed'}),
              200,
            );
          }),
        );
        addTearDown(backend.dispose);

        await backend.cancel('task-pre');
        final events = await backend.process(buildRequest('task-pre')).toList();
        expect(events.whereType<ProcessingCompleted>(), isEmpty);
        expect(events.whereType<ProcessingProgress>(), hasLength(1));
      },
    );
  });
}
