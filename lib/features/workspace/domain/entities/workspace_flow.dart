/// Etapas del flujo principal de Open Mux:
/// `Inspect` → `HardwarePreset + Orientation` → `EngineFallback` → `Queue`.
enum WorkspaceFlowStage {
  idle,
  inspecting,
  presetReady,
  engineFallback,
  queued,
  failed,
}

extension WorkspaceFlowStageX on WorkspaceFlowStage {
  String get label => switch (this) {
    WorkspaceFlowStage.idle => 'Sin contenido inspeccionado',
    WorkspaceFlowStage.inspecting => 'Inspeccionando enlace',
    WorkspaceFlowStage.presetReady => 'Preset y orientación listos',
    WorkspaceFlowStage.engineFallback => 'Esperando alternativa de motor',
    WorkspaceFlowStage.queued => 'Tarea en cola',
    WorkspaceFlowStage.failed => 'Inspección o tarea fallida',
  };
}

/// Instantánea inmutable de la máquina de estados del flujo de trabajo.
class WorkspaceFlowState {
  const WorkspaceFlowState({
    this.stage = WorkspaceFlowStage.idle,
    this.lastError,
    this.fallbackMessage,
  });

  final WorkspaceFlowStage stage;
  final String? lastError;
  final String? fallbackMessage;

  bool get isInspecting => stage == WorkspaceFlowStage.inspecting;
  bool get isPresetReady => stage == WorkspaceFlowStage.presetReady;
  bool get requiresFallback => stage == WorkspaceFlowStage.engineFallback;
  bool get isQueued => stage == WorkspaceFlowStage.queued;

  WorkspaceFlowState copyWith({
    WorkspaceFlowStage? stage,
    Object? lastError = _unset,
    Object? fallbackMessage = _unset,
  }) {
    return WorkspaceFlowState(
      stage: stage ?? this.stage,
      lastError: identical(lastError, _unset)
          ? this.lastError
          : lastError as String?,
      fallbackMessage: identical(fallbackMessage, _unset)
          ? this.fallbackMessage
          : fallbackMessage as String?,
    );
  }

  // Transiciones explícitas del flujo principal.
  WorkspaceFlowState startInspection() =>
      copyWith(stage: WorkspaceFlowStage.inspecting, lastError: null);

  WorkspaceFlowState presetAndOrientationReady() => copyWith(
    stage: WorkspaceFlowStage.presetReady,
    lastError: null,
    fallbackMessage: null,
  );

  WorkspaceFlowState inspectionFailed(String error) => copyWith(
    stage: WorkspaceFlowStage.failed,
    lastError: error,
  );

  WorkspaceFlowState fallbackRequired(String message) => copyWith(
    stage: WorkspaceFlowStage.engineFallback,
    fallbackMessage: message,
  );

  WorkspaceFlowState fallbackResolved() => copyWith(
    stage: WorkspaceFlowStage.presetReady,
    fallbackMessage: null,
  );

  WorkspaceFlowState enqueued() =>
      copyWith(stage: WorkspaceFlowStage.queued, lastError: null);

  WorkspaceFlowState taskFailed(String error) => copyWith(
    stage: WorkspaceFlowStage.failed,
    lastError: error,
  );

  WorkspaceFlowState reset() => const WorkspaceFlowState();

  static const Object _unset = Object();
}
