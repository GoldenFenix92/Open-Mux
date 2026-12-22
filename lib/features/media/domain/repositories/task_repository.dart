import '../entities/processing_task.dart';

/// Persistencia de la cola de tareas.
abstract interface class TaskRepository {
  Future<List<ProcessingTask>> loadTasks();

  Future<void> saveTasks(List<ProcessingTask> tasks);
}
