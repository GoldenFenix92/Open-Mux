import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/processing_task.dart';
import '../../domain/repositories/task_repository.dart';

/// Persiste la cola de tareas como JSON en `SharedPreferences`.
class SharedPreferencesTaskRepository implements TaskRepository {
  SharedPreferencesTaskRepository(this._preferences);

  static const String storageKey = 'open_mux.tasks.v1';
  final SharedPreferences _preferences;

  @override
  Future<List<ProcessingTask>> loadTasks() async {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return const <ProcessingTask>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <ProcessingTask>[];
      final tasks = <ProcessingTask>[];
      for (final item in decoded) {
        if (item is Map) {
          try {
            tasks.add(ProcessingTask.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {
            // Una tarea corrupta no invalida el resto de la cola.
          }
        }
      }
      return tasks;
    } catch (_) {
      return const <ProcessingTask>[];
    }
  }

  @override
  Future<void> saveTasks(List<ProcessingTask> tasks) async {
    final payload = jsonEncode(
      tasks.map((task) => task.toJson()).toList(growable: false),
    );
    await _preferences.setString(storageKey, payload);
  }
}

/// Repositorio en memoria (pruebas, entornos sin plugins o fallback).
class InMemoryTaskRepository implements TaskRepository {
  InMemoryTaskRepository([List<ProcessingTask>? initial])
    : _tasks = List<ProcessingTask>.from(initial ?? const <ProcessingTask>[]);

  List<ProcessingTask> _tasks;
  int saveCount = 0;

  @override
  Future<List<ProcessingTask>> loadTasks() async =>
      List<ProcessingTask>.unmodifiable(_tasks);

  @override
  Future<void> saveTasks(List<ProcessingTask> tasks) async {
    saveCount++;
    _tasks = List<ProcessingTask>.from(tasks);
  }
}
