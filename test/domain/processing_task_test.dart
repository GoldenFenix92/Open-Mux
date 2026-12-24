import 'package:flutter_test/flutter_test.dart';
import 'package:open_mux/features/media/domain/entities/export_config.dart';
import 'package:open_mux/features/media/domain/entities/processing_task.dart';
import 'package:open_mux/features/media/domain/entities/quality_option.dart';

void main() {
  group('Ciclo de vida de tareas', () {
    test('queued solo puede pasar a analyzing, failed o cancelled', () {
      const queued = ProcessingTaskStatus.queued;
      expect(queued.canTransitionTo(ProcessingTaskStatus.queued), isTrue);
      expect(queued.canTransitionTo(ProcessingTaskStatus.analyzing), isTrue);
      expect(queued.canTransitionTo(ProcessingTaskStatus.failed), isTrue);
      expect(queued.canTransitionTo(ProcessingTaskStatus.cancelled), isTrue);
      expect(queued.canTransitionTo(ProcessingTaskStatus.processing), isFalse);
      expect(queued.canTransitionTo(ProcessingTaskStatus.completed), isFalse);
    });

    test('analyzing puede avanzar a processing o terminar', () {
      const analyzing = ProcessingTaskStatus.analyzing;
      expect(
        analyzing.canTransitionTo(ProcessingTaskStatus.processing),
        isTrue,
      );
      expect(analyzing.canTransitionTo(ProcessingTaskStatus.completed), isTrue);
      expect(analyzing.canTransitionTo(ProcessingTaskStatus.failed), isTrue);
      expect(analyzing.canTransitionTo(ProcessingTaskStatus.cancelled), isTrue);
      expect(analyzing.canTransitionTo(ProcessingTaskStatus.queued), isFalse);
    });

    test('processing puede completar, fallar o cancelarse', () {
      const processing = ProcessingTaskStatus.processing;
      expect(
        processing.canTransitionTo(ProcessingTaskStatus.processing),
        isTrue,
      );
      expect(
        processing.canTransitionTo(ProcessingTaskStatus.completed),
        isTrue,
      );
      expect(processing.canTransitionTo(ProcessingTaskStatus.failed), isTrue);
      expect(
        processing.canTransitionTo(ProcessingTaskStatus.cancelled),
        isTrue,
      );
      expect(
        processing.canTransitionTo(ProcessingTaskStatus.analyzing),
        isFalse,
      );
      expect(processing.canTransitionTo(ProcessingTaskStatus.queued), isFalse);
    });

    test('los estados terminales no permiten transiciones', () {
      for (final terminal in <ProcessingTaskStatus>[
        ProcessingTaskStatus.completed,
        ProcessingTaskStatus.failed,
        ProcessingTaskStatus.cancelled,
      ]) {
        expect(terminal.isTerminal, isTrue);
        expect(terminal.isActive, isFalse);
        for (final next in ProcessingTaskStatus.values) {
          expect(
            terminal.canTransitionTo(next),
            isFalse,
            reason: '$terminal → $next',
          );
        }
      }
      for (final active in <ProcessingTaskStatus>[
        ProcessingTaskStatus.queued,
        ProcessingTaskStatus.analyzing,
        ProcessingTaskStatus.processing,
      ]) {
        expect(active.isActive, isTrue);
        expect(active.isTerminal, isFalse);
      }
    });
  });

  test('ProcessingTask calcula el porcentaje y conserva datos al copiar', () {
    const export = AudioExportConfiguration(
      format: AudioFormat.mp3,
      bitrateKbps: 192,
    );
    final created = DateTime(2026, 1, 2, 3, 4, 5);
    final task = ProcessingTask(
      id: 'task-1',
      sourceUrl: 'https://example.com/a',
      title: 'Título',
      export: export,
      status: ProcessingTaskStatus.queued,
      progress: 0,
      statusMessage: 'En cola…',
      createdAt: created,
    );

    expect(task.progressPercent, 0);
    final running = task.copyWith(
      status: ProcessingTaskStatus.processing,
      progress: 0.426,
      statusMessage: 'Codificando…',
    );
    expect(running.progressPercent, 43);
    expect(running.statusMessage, 'Codificando…');
    expect(running.title, 'Título');
    expect(running.createdAt, created);
    expect(running.errorMessage, isNull);

    final failed = running.copyWith(
      status: ProcessingTaskStatus.failed,
      errorMessage: 'Fallo de red',
      statusMessage: 'La tarea falló.',
    );
    expect(failed.errorMessage, 'Fallo de red');
    expect(failed.progress, 0.426);

    final cleared = failed.copyWith(clearError: true);
    expect(cleared.errorMessage, isNull);
  });
}
