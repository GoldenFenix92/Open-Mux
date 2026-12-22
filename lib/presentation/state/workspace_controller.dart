import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/error_utils.dart';
import '../../domain/entities/export_config.dart';
import '../../domain/entities/hardware_profile.dart';
import '../../domain/entities/media_metadata.dart';
import '../../domain/entities/output_catalog.dart';
import '../../domain/entities/output_quality_matrix.dart';
import '../../domain/entities/processing_request.dart';
import '../../domain/entities/processing_task.dart';
import '../../domain/entities/quality_option.dart';
import '../../domain/repositories/media_processing_backend.dart';
import '../../domain/services/hardware_capability_service.dart';
import '../../domain/services/quality_matrix_builder.dart';
import '../../domain/services/url_validator.dart';

/// Advertencia activa derivada de una opción seleccionada.
class QualityWarningItem {
  const QualityWarningItem({
    required this.optionId,
    required this.title,
    required this.reason,
  });

  factory QualityWarningItem.fromEvaluated(EvaluatedQualityOption evaluated) {
    return QualityWarningItem(
      optionId: evaluated.option.id,
      title: '${evaluated.option.dimension.label}: ${evaluated.option.label}',
      reason: evaluated.reason,
    );
  }

  final String optionId;
  final String title;
  final String reason;
}

/// Estado y casos de uso de la pantalla principal.
///
/// Mantiene la separación presentación/dominio: depende de interfaces del
/// dominio y nunca de implementaciones concretas de plataforma.
class WorkspaceController extends ChangeNotifier {
  WorkspaceController({
    required HardwareCapabilityService hardwareService,
    required MediaProcessingBackend backend,
    QualityMatrixBuilder matrixBuilder = const QualityMatrixBuilder(),
    UrlValidator urlValidator = const UrlValidator(),
    bool isWeb = kIsWeb,
  }) : _hardwareService = hardwareService,
       _backend = backend,
       _matrixBuilder = matrixBuilder,
       _urlValidator = urlValidator,
       _isWeb = isWeb;

  final HardwareCapabilityService _hardwareService;
  final MediaProcessingBackend _backend;
  final QualityMatrixBuilder _matrixBuilder;
  final UrlValidator _urlValidator;
  final bool _isWeb;

  bool _disposed = false;

  // ---------------------------------------------------------------------------
  // Hardware y matriz de calidades
  // ---------------------------------------------------------------------------
  HardwareProfile? _profile;
  OutputQualityMatrix? _matrix;
  bool _loadingHardware = false;
  bool _hardwareInitialized = false;
  String? _hardwareError;

  HardwareProfile? get hardwareProfile => _profile;
  OutputQualityMatrix? get qualityMatrix => _matrix;
  bool get isLoadingHardware => _loadingHardware;
  bool get isHardwareInitialized => _hardwareInitialized;
  String? get hardwareError => _hardwareError;
  bool get isWeb => _isWeb;

  // ---------------------------------------------------------------------------
  // Backend e inspección de URL
  // ---------------------------------------------------------------------------
  String _urlDraft = '';
  bool _inspecting = false;
  MediaMetadata? _metadata;
  Uri? _inspectedUri;
  String? _inspectedUrlText;
  String? _inspectionError;
  int _inspectionSequence = 0;

  MediaProcessingBackend get backend => _backend;
  String get backendName => _backend.name;
  bool get isDemoBackend => _backend.isDemo;
  String get urlDraft => _urlDraft;
  bool get isInspecting => _inspecting;
  MediaMetadata? get metadata => _metadata;
  String? get inspectionError => _inspectionError;

  // ---------------------------------------------------------------------------
  // Selección de exportación
  // ---------------------------------------------------------------------------
  ExportKind _exportKind = ExportKind.video;
  String _containerId = OutputCatalog.idMp4;
  String _resolutionId = OutputCatalog.id720p;
  String _frameRateId = OutputCatalog.id30fps;
  String _mp3BitrateId = OutputCatalog.id192kbps;
  bool _warningAcknowledged = false;
  String? _actionError;

  ExportKind get exportKind => _exportKind;
  bool get warningAcknowledged => _warningAcknowledged;
  String? get actionError => _actionError;

  EvaluatedQualityOption? get selectedContainer =>
      _matrix?.containerById(_containerId);
  EvaluatedQualityOption? get selectedResolution =>
      _matrix?.resolutionById(_resolutionId);
  EvaluatedQualityOption? get selectedFrameRate =>
      _matrix?.frameRateById(_frameRateId);
  EvaluatedQualityOption? get selectedMp3Bitrate =>
      _matrix?.mp3BitrateById(_mp3BitrateId);

  /// Opciones seleccionadas que exigen confirmación consciente.
  List<QualityWarningItem> get activeWarnings {
    final warnings = <QualityWarningItem>[];
    if (_exportKind == ExportKind.video) {
      for (final evaluated in <EvaluatedQualityOption?>[
        selectedContainer,
        selectedResolution,
        selectedFrameRate,
      ]) {
        if (evaluated != null && evaluated.requiresConfirmation) {
          warnings.add(QualityWarningItem.fromEvaluated(evaluated));
        }
      }
    } else {
      final evaluated = selectedMp3Bitrate;
      if (evaluated != null && evaluated.requiresConfirmation) {
        warnings.add(QualityWarningItem.fromEvaluated(evaluated));
      }
    }
    return List.unmodifiable(warnings);
  }

  bool get requiresWarningConfirmation =>
      activeWarnings.isNotEmpty && !_warningAcknowledged;

  /// `true` si todas las opciones necesarias están habilitadas.
  bool get hasEnabledSelections {
    if (_matrix == null) return false;
    if (_exportKind == ExportKind.video) {
      final container = selectedContainer;
      final resolution = selectedResolution;
      final frameRate = selectedFrameRate;
      return container != null &&
          container.enabled &&
          resolution != null &&
          resolution.enabled &&
          frameRate != null &&
          frameRate.enabled;
    }
    final bitrate = selectedMp3Bitrate;
    return bitrate != null && bitrate.enabled;
  }

  /// Motivo legible por el que no se puede iniciar una tarea, o `null` si se puede.
  String? get startBlockedReason {
    if (_matrix == null) return 'Esperando el diagnóstico de hardware…';
    if (_metadata == null || _inspectedUri == null) {
      return 'Inspecciona un enlace válido para habilitar el inicio.';
    }
    if (!hasEnabledSelections) {
      return 'La opción seleccionada no está habilitada para tu perfil.';
    }
    if (requiresWarningConfirmation) {
      return _isWeb
          ? 'Confirma la alerta de calidad de renderizado en Web para continuar.'
          : 'Confirma las advertencias de calidad para continuar.';
    }
    return null;
  }

  bool get canStartProcessing => startBlockedReason == null;

  // ---------------------------------------------------------------------------
  // Tareas
  // ---------------------------------------------------------------------------
  final List<ProcessingTask> _tasks = <ProcessingTask>[];
  final Map<String, StreamSubscription<ProcessingEvent>> _subscriptions =
      <String, StreamSubscription<ProcessingEvent>>{};
  int _taskCounter = 0;

  List<ProcessingTask> get tasks => List.unmodifiable(_tasks);
  int get activeTaskCount =>
      _tasks.where((task) => task.status.isActive).length;
  bool get hasFinishedTasks =>
      _tasks.any((task) => task.status.isTerminal);

  // ---------------------------------------------------------------------------
  // Inicialización y hardware
  // ---------------------------------------------------------------------------
  Future<void> initialize() async {
    if (_hardwareInitialized || _loadingHardware) return;
    await refreshHardware();
  }

  Future<void> refreshHardware() async {
    if (_loadingHardware || _disposed) return;
    _loadingHardware = true;
    _hardwareError = null;
    _notify();

    try {
      final profile = await _hardwareService.analyze();
      if (_disposed) return;
      final matrix = _matrixBuilder.build(profile);
      _profile = profile;
      _matrix = matrix;
      _selectDefaults(matrix);
      _warningAcknowledged = false;
      _actionError = null;
    } catch (error) {
      if (_disposed) return;
      _hardwareError = describeError(error);
    } finally {
      if (!_disposed) {
        _loadingHardware = false;
        _hardwareInitialized = true;
        _notify();
      }
    }
  }

  void _selectDefaults(OutputQualityMatrix matrix) {
    _containerId = _pickOption(matrix.videoContainers, const <String>[
      OutputCatalog.idMp4,
      OutputCatalog.idWebm,
      OutputCatalog.idMkv,
      OutputCatalog.idMov,
    ]).option.id;

    // Preferencia segura: la mejor opción sin advertencia; si no existe,
    // la primera habilitada; nunca se elige una bloqueada salvo fallback.
    _resolutionId = _pickOption(matrix.resolutions, const <String>[
      OutputCatalog.id1080p,
      OutputCatalog.id720p,
      OutputCatalog.id480p,
      OutputCatalog.id360p,
      OutputCatalog.id1440p,
      OutputCatalog.id2160p,
      OutputCatalog.id4320p,
    ]).option.id;

    _frameRateId = _pickOption(matrix.frameRates, const <String>[
      OutputCatalog.id30fps,
      OutputCatalog.id60fps,
      OutputCatalog.id120fps,
    ]).option.id;

    _mp3BitrateId = _pickOption(matrix.mp3Bitrates, const <String>[
      OutputCatalog.id192kbps,
      OutputCatalog.id256kbps,
      OutputCatalog.id128kbps,
      OutputCatalog.id320kbps,
    ]).option.id;
  }

  EvaluatedQualityOption _pickOption(
    List<EvaluatedQualityOption> options,
    List<String> preferenceOrder,
  ) {
    for (final id in preferenceOrder) {
      for (final option in options) {
        if (option.option.id == id && option.enabled && !option.requiresWarning) {
          return option;
        }
      }
    }
    for (final id in preferenceOrder) {
      for (final option in options) {
        if (option.option.id == id && option.enabled) {
          return option;
        }
      }
    }
    for (final option in options) {
      if (option.enabled) return option;
    }
    return options.first;
  }

  // ---------------------------------------------------------------------------
  // URL y metadatos
  // ---------------------------------------------------------------------------
  void updateUrlDraft(String value) {
    _urlDraft = value;
    final changedAfterInspection = _inspectedUrlText != null &&
        value.trim() != _inspectedUrlText;
    if (_inspecting || changedAfterInspection) {
      _inspectionSequence++;
      _inspecting = false;
      _metadata = null;
      _inspectedUri = null;
      _inspectedUrlText = null;
      _inspectionError = null;
      _actionError = null;
      _notify();
    }
  }

  Future<void> inspectUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    _urlDraft = rawUrl;
    final validation = _urlValidator.validate(trimmed);
    final requestId = ++_inspectionSequence;

    _metadata = null;
    _inspectedUri = null;
    _inspectedUrlText = null;
    _inspectionError = null;
    _actionError = null;

    if (!validation.isValid) {
      _inspecting = false;
      _inspectionError = validation.error;
      _notify();
      return;
    }

    _inspecting = true;
    _notify();

    try {
      final metadata = await _backend.inspect(validation.uri!);
      if (_disposed || requestId != _inspectionSequence) return;
      _metadata = metadata;
      _inspectedUri = validation.uri;
      _inspectedUrlText = trimmed;
    } catch (error) {
      if (_disposed || requestId != _inspectionSequence) return;
      _inspectionError = describeError(error);
      _metadata = null;
      _inspectedUri = null;
    } finally {
      if (!_disposed && requestId == _inspectionSequence) {
        _inspecting = false;
        _notify();
      }
    }
  }

  void clearInspection() {
    _inspectionSequence++;
    _inspecting = false;
    _metadata = null;
    _inspectedUri = null;
    _inspectedUrlText = null;
    _inspectionError = null;
    _actionError = null;
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Selección de opciones
  // ---------------------------------------------------------------------------
  void selectExportKind(ExportKind kind) {
    if (_exportKind == kind) return;
    _exportKind = kind;
    _resetSelectionsFeedback();
    _notify();
  }

  void selectVideoContainer(String id) {
    final option = _matrix?.containerById(id);
    if (option == null || !option.enabled || _containerId == id) return;
    _containerId = id;
    _resetSelectionsFeedback();
    _notify();
  }

  void selectResolution(String id) {
    final option = _matrix?.resolutionById(id);
    if (option == null || !option.enabled || _resolutionId == id) return;
    _resolutionId = id;
    _resetSelectionsFeedback();
    _notify();
  }

  void selectFrameRate(String id) {
    final option = _matrix?.frameRateById(id);
    if (option == null || !option.enabled || _frameRateId == id) return;
    _frameRateId = id;
    _resetSelectionsFeedback();
    _notify();
  }

  void selectMp3Bitrate(String id) {
    final option = _matrix?.mp3BitrateById(id);
    if (option == null || !option.enabled || _mp3BitrateId == id) return;
    _mp3BitrateId = id;
    _resetSelectionsFeedback();
    _notify();
  }

  void setWarningAcknowledged(bool value) {
    final next = value && activeWarnings.isNotEmpty;
    if (_warningAcknowledged == next) return;
    _warningAcknowledged = next;
    _actionError = null;
    _notify();
  }

  void _resetSelectionsFeedback() {
    _warningAcknowledged = false;
    _actionError = null;
  }

  // ---------------------------------------------------------------------------
  // Inicio y ciclo de vida de tareas
  // ---------------------------------------------------------------------------
  /// Valida todo y crea una tarea. Devuelve `false` si falta confirmación o datos.
  bool startProcessing() {
    final blockedReason = startBlockedReason;
    if (blockedReason != null) {
      _actionError = blockedReason;
      _notify();
      return false;
    }

    final metadata = _metadata!;
    final sourceUri = _inspectedUri!;
    final ExportConfiguration export;
    if (_exportKind == ExportKind.video) {
      export = VideoExportConfiguration(
        container: selectedContainer!.option.container!,
        resolution: selectedResolution!.option,
        frameRate: selectedFrameRate!.option,
      );
    } else {
      export = Mp3ExportConfiguration(
        bitrateKbps: selectedMp3Bitrate!.option.bitrateKbps!,
      );
    }

    final now = DateTime.now();
    final taskId = 'task-${now.microsecondsSinceEpoch}-${++_taskCounter}';
    final request = ProcessingRequest(
      taskId: taskId,
      sourceUrl: sourceUri.toString(),
      title: metadata.title,
      export: export,
    );
    final task = ProcessingTask(
      id: taskId,
      sourceUrl: sourceUri.toString(),
      title: metadata.title,
      export: export,
      status: ProcessingTaskStatus.queued,
      progress: 0,
      statusMessage: 'En cola…',
      createdAt: now,
      updatedAt: now,
      isDemo: _backend.isDemo,
    );

    _tasks.insert(0, task);
    _actionError = null;
    // Cada nueva ejecución requiere confirmar de nuevo si aplica advertencia.
    _warningAcknowledged = false;
    _notify();
    _runTask(request);
    return true;
  }

  void _runTask(ProcessingRequest request) {
    final taskId = request.taskId;
    if (!_updateTask(
      taskId,
      status: ProcessingTaskStatus.analyzing,
      progress: 0.01,
      statusMessage: 'Analizando contenido…',
    )) {
      return;
    }

    final subscription = _backend.process(request).listen(
      (event) {
        if (_disposed) return;
        final current = _taskById(taskId);
        if (current == null || current.status.isTerminal) return;

        switch (event) {
          case ProcessingProgress(:final progress, :final message, :final status):
            _updateTask(
              taskId,
              status: status,
              progress: progress,
              statusMessage: message,
            );
          case ProcessingCompleted(:final outputLocation):
            _updateTask(
              taskId,
              status: ProcessingTaskStatus.completed,
              progress: 1,
              statusMessage: 'Tarea completada.',
              outputLocation: outputLocation,
            );
          case ProcessingFailed(:final message):
            _updateTask(
              taskId,
              status: ProcessingTaskStatus.failed,
              statusMessage: 'La tarea falló.',
              errorMessage: message,
            );
          case ProcessingCancelled(:final message):
            _updateTask(
              taskId,
              status: ProcessingTaskStatus.cancelled,
              statusMessage: message,
            );
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_disposed) return;
        final current = _taskById(taskId);
        if (current == null || current.status.isTerminal) return;
        _updateTask(
          taskId,
          status: ProcessingTaskStatus.failed,
          statusMessage: 'La tarea falló.',
          errorMessage: describeError(error),
        );
      },
      onDone: () {
        if (_disposed) return;
        _subscriptions.remove(taskId);
        final current = _taskById(taskId);
        if (current != null && current.status.isActive) {
          _updateTask(
            taskId,
            status: ProcessingTaskStatus.failed,
            statusMessage: 'La tarea falló.',
            errorMessage: 'El backend finalizó sin completar la tarea.',
          );
        }
      },
      cancelOnError: false,
    );
    _subscriptions[taskId] = subscription;
  }

  Future<void> cancelTask(String taskId) async {
    final task = _taskById(taskId);
    if (task == null || !task.status.isActive) return;

    final subscription = _subscriptions.remove(taskId);
    if (subscription != null) {
      try {
        await subscription.cancel();
      } catch (_) {
        // La cancelación local continúa aunque el stream haya fallado.
      }
    }
    _updateTask(
      taskId,
      status: ProcessingTaskStatus.cancelled,
      statusMessage: 'Cancelada por el usuario.',
    );
    try {
      await _backend.cancel(taskId);
    } catch (_) {
      // La tarea ya está marcada como cancelada en la interfaz.
    }
  }

  void removeTask(String taskId) {
    final task = _taskById(taskId);
    if (task == null || !task.status.isTerminal) return;
    _tasks.removeWhere((candidate) => candidate.id == taskId);
    _notify();
  }

  void clearFinishedTasks() {
    final before = _tasks.length;
    _tasks.removeWhere((task) => task.status.isTerminal);
    if (_tasks.length != before) _notify();
  }

  ProcessingTask? _taskById(String taskId) {
    for (final task in _tasks) {
      if (task.id == taskId) return task;
    }
    return null;
  }

  bool _updateTask(
    String taskId, {
    ProcessingTaskStatus? status,
    double? progress,
    String? statusMessage,
    String? errorMessage,
    String? outputLocation,
  }) {
    if (_disposed) return false;
    final index = _tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return false;
    final current = _tasks[index];
    final nextStatus = status ?? current.status;
    if (!current.status.canTransitionTo(nextStatus)) return false;

    _tasks[index] = current.copyWith(
      status: nextStatus,
      progress: progress?.clamp(0.0, 1.0).toDouble(),
      statusMessage: statusMessage,
      errorMessage: errorMessage,
      outputLocation: outputLocation,
      updatedAt: DateTime.now(),
    );
    _notify();
    return true;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions.values) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    unawaited(_backend.dispose());
    super.dispose();
  }
}
