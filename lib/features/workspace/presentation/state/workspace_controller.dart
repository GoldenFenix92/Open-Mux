import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../../../core/errors/error_utils.dart';
import '../../../../platform/clipboard/clipboard_gateway.dart';
import '../../../../platform/downloads/download_gateway.dart';
import '../../../../platform/downloads/download_gateway_base.dart';
import '../../../../platform/downloads/download_gateway_stub.dart';
import '../../../../platform/notifications/notification_gateway.dart';
import '../../../../platform/share/share_gateway.dart';
import '../../../../platform/share/share_intent_gateway.dart';
import '../widgets/download_confirmation_dialog.dart';
import '../../../hardware/domain/entities/hardware_profile.dart';
import '../../../hardware/domain/services/hardware_capability_service.dart';
import '../../../media/domain/entities/engine_strategy.dart';
import '../../../media/domain/entities/export_config.dart';
import '../../../media/domain/entities/media_metadata.dart';
import '../../../media/domain/entities/media_orientation.dart';
import '../../../media/domain/entities/output_catalog.dart';
import '../../../media/domain/entities/output_quality_matrix.dart';
import '../../../media/domain/entities/processing_request.dart';
import '../../../media/domain/entities/processing_task.dart';
import '../../../media/domain/entities/quality_option.dart';
import '../../../media/domain/engines/media_engine_adapter.dart';
import '../../../media/domain/repositories/task_repository.dart';
import '../../../media/data/repositories/shared_preferences_task_repository.dart';
import '../../../media/domain/services/batch_url_parser.dart';
import '../../../media/domain/services/quality_matrix_builder.dart';
import '../../../media/domain/services/smart_preset_builder.dart';
import '../../../media/domain/services/url_validator.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/domain/entities/dependency_install.dart';
import '../../../settings/domain/services/dependency_installer.dart';
import '../../domain/entities/workspace_flow.dart';

/// Proveedor Riverpod del controlador de estado de la pantalla principal.
///
/// `OpenMuxApp` lo sobrescribe con la instancia construida mediante `get_it`
/// (o con la instancia inyectada en pruebas).
final StateNotifierProvider<WorkspaceController, WorkspaceState>
workspaceControllerProvider =
    StateNotifierProvider<WorkspaceController, WorkspaceState>(
      (ref) => throw UnimplementedError(
        'workspaceControllerProvider debe sobrescribirse en ProviderScope.',
      ),
    );

/// Fábrica de motores que se reconstruye cuando cambian los ajustes.
typedef MediaEngineBuilder = MediaEngineAdapter Function(AppSettings settings);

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

/// Estado inmutable de la pantalla principal.
@immutable
class WorkspaceState {
  const WorkspaceState({
    this.hardwareProfile,
    this.qualityMatrix,
    this.isLoadingHardware = false,
    this.isHardwareInitialized = false,
    this.hardwareError,
    this.urlDraft = '',
    this.isInspecting = false,
    this.metadata,
    this.inspectedUri,
    this.inspectionError,
    this.exportKind = ExportKind.video,
    this.containerId = OutputCatalog.idMp4,
    this.codecId = OutputCatalog.idH264,
    this.resolutionId = OutputCatalog.id720p,
    this.frameRateId = OutputCatalog.id30fps,
    this.audioFormatId = OutputCatalog.idMp3,
    this.audioBitrateId = OutputCatalog.id192kbps,
    this.warningAcknowledged = false,
    this.actionError,
    this.actionMessage,
    this.tasks = const <ProcessingTask>[],
    this.batchLinks = const <Uri>[],
    this.batchMessage,
    this.clipboardSuggestion,
    this.settings = const AppSettings(),
    this.outputOrientation = OutputOrientation.original,
    this.presetSummary,
    this.presetNotes = const <String>[],
    this.recommendedIds = const <String>{},
    this.flow = const WorkspaceFlowState(),
    this.engineFallbackMessage,
    this.fallbackGuidance = const <String>[],
    this.isInstallingDependencies = false,
    this.installProgress,
    this.installMessage,
    this.installError,
    this.isAdvancedMode = false,
  });

  final HardwareProfile? hardwareProfile;
  final OutputQualityMatrix? qualityMatrix;
  final bool isLoadingHardware;
  final bool isHardwareInitialized;
  final String? hardwareError;

  final String urlDraft;
  final bool isInspecting;
  final MediaMetadata? metadata;
  final Uri? inspectedUri;
  final String? inspectionError;

  final ExportKind exportKind;
  final String containerId;
  final String codecId;
  final String resolutionId;
  final String frameRateId;
  final String audioFormatId;
  final String audioBitrateId;
  final bool warningAcknowledged;
  final String? actionError;
  final String? actionMessage;

  final List<ProcessingTask> tasks;

  /// Enlaces aceptados para el siguiente lote (ya deduplicados).
  final List<Uri> batchLinks;
  final String? batchMessage;

  /// Enlace http(s) detectado en el portapapeles, pendiente de aceptar.
  final String? clipboardSuggestion;

  final AppSettings settings;

  /// Orientación de salida seleccionada (detectada al inspeccionar por defecto).
  final OutputOrientation outputOrientation;

  /// Resumen y notas del preset inteligente aplicado al inspeccionar.
  final String? presetSummary;
  final List<String> presetNotes;

  /// Identificadores de opciones recomendadas por el preset inteligente.
  final Set<String> recommendedIds;

  /// Máquina de estados `Inspect -> Preset -> EngineFallback -> Queue`.
  final WorkspaceFlowState flow;

  /// Aviso de fallback de motor (remoto caído o dependencias locales ausentes).
  final String? engineFallbackMessage;
  final List<String> fallbackGuidance;

  /// Estado de la descarga/instalación bajo demanda de yt-dlp/FFmpeg.
  final bool isInstallingDependencies;
  final DependencyInstallProgress? installProgress;
  final String? installMessage;
  final String? installError;
  final bool isAdvancedMode;

  WorkspaceState copyWith({
    Object? hardwareProfile = _unset,
    Object? qualityMatrix = _unset,
    bool? isLoadingHardware,
    bool? isHardwareInitialized,
    Object? hardwareError = _unset,
    String? urlDraft,
    bool? isInspecting,
    Object? metadata = _unset,
    Object? inspectedUri = _unset,
    Object? inspectionError = _unset,
    ExportKind? exportKind,
    String? containerId,
    String? codecId,
    String? resolutionId,
    String? frameRateId,
    String? audioFormatId,
    String? audioBitrateId,
    bool? warningAcknowledged,
    Object? actionError = _unset,
    Object? actionMessage = _unset,
    List<ProcessingTask>? tasks,
    List<Uri>? batchLinks,
    Object? batchMessage = _unset,
    Object? clipboardSuggestion = _unset,
    AppSettings? settings,
    OutputOrientation? outputOrientation,
    Object? presetSummary = _unset,
    List<String>? presetNotes,
    Set<String>? recommendedIds,
    WorkspaceFlowState? flow,
    Object? engineFallbackMessage = _unset,
    List<String>? fallbackGuidance,
    bool? isInstallingDependencies,
    Object? installProgress = _unset,
    Object? installMessage = _unset,
    Object? installError = _unset,
    bool? isAdvancedMode,
  }) {
    return WorkspaceState(
      hardwareProfile: identical(hardwareProfile, _unset)
          ? this.hardwareProfile
          : hardwareProfile as HardwareProfile?,
      qualityMatrix: identical(qualityMatrix, _unset)
          ? this.qualityMatrix
          : qualityMatrix as OutputQualityMatrix?,
      isLoadingHardware: isLoadingHardware ?? this.isLoadingHardware,
      isHardwareInitialized:
          isHardwareInitialized ?? this.isHardwareInitialized,
      hardwareError: identical(hardwareError, _unset)
          ? this.hardwareError
          : hardwareError as String?,
      urlDraft: urlDraft ?? this.urlDraft,
      isInspecting: isInspecting ?? this.isInspecting,
      metadata: identical(metadata, _unset)
          ? this.metadata
          : metadata as MediaMetadata?,
      inspectedUri: identical(inspectedUri, _unset)
          ? this.inspectedUri
          : inspectedUri as Uri?,
      inspectionError: identical(inspectionError, _unset)
          ? this.inspectionError
          : inspectionError as String?,
      exportKind: exportKind ?? this.exportKind,
      containerId: containerId ?? this.containerId,
      codecId: codecId ?? this.codecId,
      resolutionId: resolutionId ?? this.resolutionId,
      frameRateId: frameRateId ?? this.frameRateId,
      audioFormatId: audioFormatId ?? this.audioFormatId,
      audioBitrateId: audioBitrateId ?? this.audioBitrateId,
      warningAcknowledged: warningAcknowledged ?? this.warningAcknowledged,
      actionError: identical(actionError, _unset)
          ? this.actionError
          : actionError as String?,
      actionMessage: identical(actionMessage, _unset)
          ? this.actionMessage
          : actionMessage as String?,
      tasks: tasks ?? this.tasks,
      batchLinks: batchLinks ?? this.batchLinks,
      batchMessage: identical(batchMessage, _unset)
          ? this.batchMessage
          : batchMessage as String?,
      clipboardSuggestion: identical(clipboardSuggestion, _unset)
          ? this.clipboardSuggestion
          : clipboardSuggestion as String?,
      settings: settings ?? this.settings,
      outputOrientation: outputOrientation ?? this.outputOrientation,
      presetSummary: identical(presetSummary, _unset)
          ? this.presetSummary
          : presetSummary as String?,
      presetNotes: presetNotes ?? this.presetNotes,
      recommendedIds: recommendedIds ?? this.recommendedIds,
      flow: flow ?? this.flow,
      engineFallbackMessage: identical(engineFallbackMessage, _unset)
          ? this.engineFallbackMessage
          : engineFallbackMessage as String?,
      fallbackGuidance: fallbackGuidance ?? this.fallbackGuidance,
      isInstallingDependencies:
          isInstallingDependencies ?? this.isInstallingDependencies,
      installProgress: identical(installProgress, _unset)
          ? this.installProgress
          : installProgress as DependencyInstallProgress?,
      installMessage: identical(installMessage, _unset)
          ? this.installMessage
          : installMessage as String?,
      installError: identical(installError, _unset)
          ? this.installError
          : installError as String?,
      isAdvancedMode: isAdvancedMode ?? this.isAdvancedMode,
    );
  }
}

const Object _unset = Object();

/// Estado y casos de uso de la pantalla principal.
///
/// Extiende [StateNotifier] (Riverpod) y depende solo de contratos del dominio
/// y gateways de plataforma inyectables. La cola es secuencial FIFO y se
/// persiste mediante [TaskRepository].
class WorkspaceController extends StateNotifier<WorkspaceState> {
  WorkspaceController({
    required HardwareCapabilityService hardwareService,
    MediaEngineAdapter? backend,
    MediaEngineBuilder? engineBuilder,
    AppSettings settings = const AppSettings(),
    TaskRepository? taskRepository,
    DownloadGateway? downloadGateway,
    ClipboardGateway? clipboardGateway,
    ShareGateway? shareGateway,
    NotificationGateway? notificationGateway,
    ShareIntentGateway? shareIntentGateway,
    DependencyInstaller dependencyInstaller =
        const UnsupportedDependencyInstaller(),
    http.Client? httpClient,
    QualityMatrixBuilder matrixBuilder = const QualityMatrixBuilder(),
    SmartPresetBuilder presetBuilder = const SmartPresetBuilder(),
    UrlValidator urlValidator = const UrlValidator(),
    BatchUrlParser batchParser = const BatchUrlParser(),
    bool isWeb = kIsWeb,
    bool isMobile = false,
  }) : assert(
         backend != null || engineBuilder != null,
         'Debes inyectar un backend o un engineBuilder.',
       ),
       _hardwareService = hardwareService,
       _engineBuilder = engineBuilder,
       _engine = backend ?? engineBuilder!(settings),
       _settings = settings,
       _taskRepository = taskRepository ?? InMemoryTaskRepository(),
       _downloadGateway = downloadGateway ?? const UnsupportedDownloadGateway(),
       _clipboardGateway =
           clipboardGateway ?? const UnsupportedClipboardGateway(),
       _shareGateway = shareGateway ?? const NoopShareGateway(),
       _notificationGateway =
           notificationGateway ?? const NoopNotificationGateway(),
       _shareIntentGateway =
           shareIntentGateway ?? const NoopShareIntentGateway(),
       _dependencyInstaller = dependencyInstaller,
       _httpClient = httpClient,
       _ownsHttpClient = httpClient == null,
       _matrixBuilder = matrixBuilder,
       _presetBuilder = presetBuilder,
       _urlValidator = urlValidator,
       _batchParser = batchParser,
       _isWeb = isWeb,
       _isMobile = isMobile,
       super(WorkspaceState(settings: settings));

  final HardwareCapabilityService _hardwareService;
  final MediaEngineBuilder? _engineBuilder;
  MediaEngineAdapter _engine;
  MediaEngineAdapter? _runningEngine;
  AppSettings _settings;
  AppSettings? _pendingEngineSettings;
  final TaskRepository _taskRepository;
  final DownloadGateway _downloadGateway;
  final ClipboardGateway _clipboardGateway;
  final ShareGateway _shareGateway;
  final NotificationGateway _notificationGateway;
  final ShareIntentGateway _shareIntentGateway;
  final DependencyInstaller _dependencyInstaller;
  final http.Client? _httpClient;
  final bool _ownsHttpClient;
  final QualityMatrixBuilder _matrixBuilder;
  final SmartPresetBuilder _presetBuilder;
  final UrlValidator _urlValidator;
  final BatchUrlParser _batchParser;
  final bool _isWeb;
  final bool _isMobile;

  bool _disposed = false;
  bool _tasksLoaded = false;
  bool _shareIntentInitialized = false;
  StreamSubscription<Uri>? _shareSubscription;

  /// URLs ya inspeccionadas o encoladas en esta sesión.
  final Set<String> _processedUrlKeys = <String>{};

  /// URLs descartadas explícitamente desde el banner del portapapeles.
  final Set<String> _ignoredClipboardKeys = <String>{};

  /// Último enlace http(s) válido leído del portapapeles.
  String? _lastClipboardUrl;

  // Sobrescrituras manuales del preset inteligente para la inspección actual.
  bool _manualExportKindOverride = false;
  bool _manualContainerOverride = false;
  bool _manualCodecOverride = false;
  bool _manualResolutionOverride = false;
  bool _manualFrameRateOverride = false;
  bool _manualAudioFormatOverride = false;
  bool _manualAudioBitrateOverride = false;
  bool _manualOrientationOverride = false;

  void _resetManualOverrides() {
    _manualExportKindOverride = false;
    _manualContainerOverride = false;
    _manualCodecOverride = false;
    _manualResolutionOverride = false;
    _manualFrameRateOverride = false;
    _manualAudioFormatOverride = false;
    _manualAudioBitrateOverride = false;
    _manualOrientationOverride = false;
  }

  // ---------------------------------------------------------------------------
  // Hardware y matriz de calidades
  // ---------------------------------------------------------------------------
  HardwareProfile? get hardwareProfile => state.hardwareProfile;
  OutputQualityMatrix? get qualityMatrix => state.qualityMatrix;
  bool get isLoadingHardware => state.isLoadingHardware;
  bool get isHardwareInitialized => state.isHardwareInitialized;
  String? get hardwareError => state.hardwareError;
  bool get isWeb => _isWeb;
  bool get isMobile => _isMobile;

  EnginePlatform get platform => _isWeb
      ? EnginePlatform.web
      : (_isMobile ? EnginePlatform.mobile : EnginePlatform.desktop);

  /// `true` si esta plataforma permite descargar binarios del motor local.
  bool get supportsLocalDependencyInstall =>
      _dependencyInstaller.isSupported &&
      (platform == EnginePlatform.desktop ||
          (platform == EnginePlatform.mobile &&
              _dependencyInstaller is! UnsupportedDependencyInstaller));

  bool get canInstallDependencies => supportsLocalDependencyInstall;

  WorkspaceFlowStage get flowStage => state.flow.stage;
  String? get engineFallbackMessage => state.engineFallbackMessage;
  List<String> get fallbackGuidance => state.fallbackGuidance;
  bool get isInstallingDependencies => state.isInstallingDependencies;
  DependencyInstallProgress? get installProgress => state.installProgress;
  String? get installMessage => state.installMessage;
  String? get installError => state.installError;

  String? get presetSummary => state.presetSummary;
  List<String> get presetNotes => state.presetNotes;
  Set<String> get recommendedIds => state.recommendedIds;

  OutputOrientation get outputOrientation => state.outputOrientation;
  bool get selectedOrientationIsManual => _manualOrientationOverride;
  DetectedOrientation get detectedOrientation =>
      state.metadata?.detectedOrientation ?? DetectedOrientation.landscape;
  String get orientationEffect =>
      state.outputOrientation.effectFor(detectedOrientation);

  // ---------------------------------------------------------------------------
  // Motor e inspección de URL
  // ---------------------------------------------------------------------------
  MediaEngineAdapter get backend => _engine;
  String get backendName => _engine.name;
  bool get isEngineUnconfigured => _engine.kind == MediaEngineKind.unconfigured;
  MediaEngineKind get engineKind => _engine.kind;
  EngineCapabilities get engineCapabilities => _engine.capabilities;
  AppSettings get settings => _settings;

  bool get isAdvancedMode => state.isAdvancedMode;
  void setAdvancedMode(bool value) {
    if (state.isAdvancedMode == value) return;
    _emit(state.copyWith(isAdvancedMode: value));
  }

  void toggleAdvancedMode() => setAdvancedMode(!state.isAdvancedMode);

  String get urlDraft => state.urlDraft;
  bool get isInspecting => state.isInspecting;
  MediaMetadata? get metadata => state.metadata;
  Uri? get inspectedUri => state.inspectedUri;
  String? get inspectionError => state.inspectionError;

  // ---------------------------------------------------------------------------
  // Selección de exportación
  // ---------------------------------------------------------------------------
  ExportKind get exportKind => state.exportKind;
  bool get warningAcknowledged => state.warningAcknowledged;
  String? get actionError => state.actionError;
  String? get actionMessage => state.actionMessage;
  DownloadGateway get downloadGateway => _downloadGateway;

  EvaluatedQualityOption? get selectedContainer =>
      state.qualityMatrix?.containerById(state.containerId);
  EvaluatedQualityOption? get selectedCodec =>
      state.qualityMatrix?.codecById(state.codecId);
  EvaluatedQualityOption? get selectedResolution =>
      state.qualityMatrix?.resolutionById(state.resolutionId);
  EvaluatedQualityOption? get selectedFrameRate =>
      state.qualityMatrix?.frameRateById(state.frameRateId);
  EvaluatedQualityOption? get selectedAudioFormat =>
      state.qualityMatrix?.audioFormatById(state.audioFormatId);
  EvaluatedQualityOption? get selectedAudioBitrate =>
      state.qualityMatrix?.audioBitrateById(state.audioBitrateId);

  /// Alias histórico para el bitrate de audio (originalmente solo MP3).
  EvaluatedQualityOption? get selectedMp3Bitrate => selectedAudioBitrate;

  /// Opciones seleccionadas que exigen confirmación consciente.
  List<QualityWarningItem> get activeWarnings {
    final warnings = <QualityWarningItem>[];
    if (exportKind == ExportKind.video) {
      for (final evaluated in <EvaluatedQualityOption?>[
        selectedContainer,
        selectedCodec,
        selectedResolution,
        selectedFrameRate,
      ]) {
        if (evaluated != null && evaluated.requiresConfirmation) {
          warnings.add(QualityWarningItem.fromEvaluated(evaluated));
        }
      }
    } else {
      for (final evaluated in <EvaluatedQualityOption?>[
        selectedAudioFormat,
        selectedAudioBitrate,
      ]) {
        if (evaluated != null && evaluated.requiresConfirmation) {
          warnings.add(QualityWarningItem.fromEvaluated(evaluated));
        }
      }
    }
    return List.unmodifiable(warnings);
  }

  bool get requiresWarningConfirmation =>
      activeWarnings.isNotEmpty && !warningAcknowledged;

  /// `true` si todas las opciones necesarias están habilitadas.
  bool get hasEnabledSelections {
    if (state.qualityMatrix == null) return false;
    if (exportKind == ExportKind.video) {
      final container = selectedContainer;
      final codec = selectedCodec;
      final resolution = selectedResolution;
      final frameRate = selectedFrameRate;
      return container != null &&
          container.enabled &&
          codec != null &&
          codec.enabled &&
          resolution != null &&
          resolution.enabled &&
          frameRate != null &&
          frameRate.enabled;
    }
    final format = selectedAudioFormat;
    final bitrate = selectedAudioBitrate;
    return format != null &&
        format.enabled &&
        bitrate != null &&
        bitrate.enabled;
  }

  /// Motivo legible por el que no se puede iniciar una tarea, o `null` si se puede.
  String? get startBlockedReason {
    if (state.qualityMatrix == null) {
      return 'Esperando el diagnóstico de hardware…';
    }
    if (state.metadata == null || state.inspectedUri == null) {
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

  /// Motivo por el que no se puede procesar el lote actual.
  String? get batchStartBlockedReason {
    if (state.qualityMatrix == null) {
      return 'Esperando el diagnóstico de hardware…';
    }
    if (state.batchLinks.isEmpty) {
      return 'Añade al menos un enlace al lote.';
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

  bool get canStartBatch => batchStartBlockedReason == null;

  // ---------------------------------------------------------------------------
  // Lote y portapapeles
  // ---------------------------------------------------------------------------
  List<Uri> get batchLinks => state.batchLinks;
  String? get batchMessage => state.batchMessage;
  String? get clipboardSuggestion => state.clipboardSuggestion;

  // ---------------------------------------------------------------------------
  // Tareas
  // ---------------------------------------------------------------------------
  List<ProcessingTask> get tasks => state.tasks;
  int get activeTaskCount =>
      state.tasks.where((task) => task.status.isActive).length;
  bool get hasFinishedTasks =>
      state.tasks.any((task) => task.status.isTerminal);

  String? _activeTaskId;
  final Map<String, StreamSubscription<ProcessingEvent>> _subscriptions =
      <String, StreamSubscription<ProcessingEvent>>{};
  int _taskCounter = 0;

  // ---------------------------------------------------------------------------
  // Inicialización
  // ---------------------------------------------------------------------------
  Future<void> initialize() async {
    await _loadPersistedTasks();
    if (!state.isHardwareInitialized && !state.isLoadingHardware) {
      await refreshHardware();
    }
    unawaited(_initializeShareIntent());
    if (_settings.clipboardAutoDetect) {
      unawaited(checkClipboard());
    }
  }

  Future<void> refreshHardware() async {
    if (state.isLoadingHardware || _disposed) return;
    _emit(state.copyWith(isLoadingHardware: true, hardwareError: null));
    try {
      final profile = await _hardwareService.analyze();
      if (_disposed || !mounted) return;
      final matrix = _matrixBuilder.build(profile);
      _emit(
        _applyDefaults(
          state.copyWith(
            hardwareProfile: profile,
            qualityMatrix: matrix,
            warningAcknowledged: false,
            actionError: null,
          ),
          matrix,
        ),
      );
    } catch (error) {
      if (_disposed || !mounted) return;
      _emit(state.copyWith(hardwareError: describeError(error)));
    } finally {
      if (!_disposed && mounted) {
        _emit(
          state.copyWith(isLoadingHardware: false, isHardwareInitialized: true),
        );
      }
    }
  }

  WorkspaceState _applyDefaults(
    WorkspaceState current,
    OutputQualityMatrix matrix,
  ) {
    final container = _pickOption(matrix.videoContainers, const <String>[
      OutputCatalog.idMp4,
      OutputCatalog.idWebm,
      OutputCatalog.idMkv,
      OutputCatalog.idMov,
    ]);
    final compatibleCodecs = matrix.videoCodecs
        .where(
          (codec) => OutputCatalog.isContainerCompatible(
            container.option.container!,
            codec.option.videoCodec!,
          ),
        )
        .toList(growable: false);
    var codec = _pickOption(
      compatibleCodecs.isEmpty ? matrix.videoCodecs : compatibleCodecs,
      const <String>[
        OutputCatalog.idH264,
        OutputCatalog.idVp9,
        OutputCatalog.idAv1,
      ],
    );
    var containerOption = container;
    if (compatibleCodecs.isEmpty ||
        !OutputCatalog.isContainerCompatible(
          container.option.container!,
          codec.option.videoCodec!,
        )) {
      final alternative = matrix.videoContainers.where(
        (candidate) =>
            candidate.enabled &&
            OutputCatalog.isContainerCompatible(
              candidate.option.container!,
              codec.option.videoCodec!,
            ),
      );
      if (alternative.isNotEmpty) containerOption = alternative.first;
    }

    final resolution = _pickOption(matrix.resolutions, const <String>[
      OutputCatalog.id1080p,
      OutputCatalog.id720p,
      OutputCatalog.id480p,
      OutputCatalog.id360p,
      OutputCatalog.id1440p,
      OutputCatalog.id2160p,
      OutputCatalog.id4320p,
    ]);
    final frameRate = _pickOption(matrix.frameRates, const <String>[
      OutputCatalog.id30fps,
      OutputCatalog.id60fps,
      OutputCatalog.id120fps,
    ]);
    final audioFormat = _pickOption(matrix.audioFormats, const <String>[
      OutputCatalog.idMp3,
      OutputCatalog.idM4a,
      OutputCatalog.idOpus,
    ]);
    final audioBitrate = _pickOption(matrix.audioBitrates, const <String>[
      OutputCatalog.id192kbps,
      OutputCatalog.id256kbps,
      OutputCatalog.id128kbps,
      OutputCatalog.id320kbps,
    ]);

    return current.copyWith(
      containerId: containerOption.option.id,
      codecId: codec.option.id,
      resolutionId: resolution.option.id,
      frameRateId: frameRate.option.id,
      audioFormatId: audioFormat.option.id,
      audioBitrateId: audioBitrate.option.id,
    );
  }

  EvaluatedQualityOption _pickOption(
    List<EvaluatedQualityOption> options,
    List<String> preferenceOrder,
  ) {
    for (final id in preferenceOrder) {
      for (final option in options) {
        if (option.option.id == id &&
            option.enabled &&
            !option.requiresWarning) {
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
  // URL, metadatos y lote
  // ---------------------------------------------------------------------------
  void updateUrlDraft(String value) {
    final changedAfterInspection =
        state.inspectedUri != null &&
        value.trim() != (state.inspectedUri?.toString() ?? '');
    if (state.isInspecting || changedAfterInspection) {
      _inspectionSequence++;
      _resetManualOverrides();
      _emit(
        state.copyWith(
          urlDraft: value,
          isInspecting: false,
          metadata: null,
          inspectedUri: null,
          inspectionError: null,
          actionError: null,
          presetSummary: null,
          presetNotes: const <String>[],
          recommendedIds: const <String>{},
          outputOrientation: OutputOrientation.original,
          flow: state.flow.reset(),
          engineFallbackMessage: null,
          fallbackGuidance: const <String>[],
        ),
      );
      return;
    }
    _emit(state.copyWith(urlDraft: value));
  }

  int _inspectionSequence = 0;

  Future<void> inspectUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final validation = _urlValidator.validate(trimmed);
    final requestId = ++_inspectionSequence;
    _resetManualOverrides();

    _emit(
      state.copyWith(
        urlDraft: rawUrl,
        metadata: null,
        inspectedUri: null,
        inspectionError: null,
        actionError: null,
        actionMessage: null,
        presetSummary: null,
        presetNotes: const <String>[],
        recommendedIds: const <String>{},
        engineFallbackMessage: null,
        fallbackGuidance: const <String>[],
        installError: null,
        installMessage: null,
        flow: state.flow.startInspection(),
      ),
    );

    if (!validation.isValid) {
      _emit(
        state.copyWith(
          isInspecting: false,
          inspectionError: validation.error,
          flow: state.flow.inspectionFailed(
            validation.error ?? 'Enlace inválido.',
          ),
        ),
      );
      return;
    }

    _emit(state.copyWith(isInspecting: true));

    try {
      final metadata = await _engine.inspect(validation.uri!);
      if (_disposed || !mounted || requestId != _inspectionSequence) return;
      _processedUrlKeys.add(BatchUrlParser.normalizeKey(validation.uri!));
      final preset = _buildPreset(metadata);
      final next = _applyPreset(
        state.copyWith(
          isInspecting: false,
          metadata: metadata,
          inspectedUri: validation.uri,
          inspectionError: null,
          engineFallbackMessage: null,
          fallbackGuidance: const <String>[],
          warningAcknowledged: false,
          actionError: null,
        ),
        preset,
      );
      _emit(next.copyWith(flow: state.flow.presetAndOrientationReady()));
    } catch (error) {
      if (_disposed || !mounted || requestId != _inspectionSequence) return;
      final message = describeError(error);
      final fallback = _fallbackNoticeFor(message);
      _emit(
        state.copyWith(
          isInspecting: false,
          inspectionError: message,
          metadata: null,
          inspectedUri: null,
          presetSummary: null,
          presetNotes: const <String>[],
          recommendedIds: const <String>{},
          engineFallbackMessage: fallback?.message,
          fallbackGuidance: fallback?.guidance ?? const <String>[],
          flow: fallback == null
              ? state.flow.inspectionFailed(message)
              : state.flow.fallbackRequired(fallback.message),
        ),
      );
    }
  }

  SmartPreset? _buildPreset(MediaMetadata metadata) {
    final profile = state.hardwareProfile;
    final matrix = state.qualityMatrix;
    if (profile == null || matrix == null) return null;
    return _presetBuilder.build(
      profile: profile,
      matrix: matrix,
      metadata: metadata,
    );
  }

  WorkspaceState _applyPreset(WorkspaceState current, SmartPreset? preset) {
    final orientation = _manualOrientationOverride
        ? current.outputOrientation
        : (preset?.orientation ?? OutputOrientation.original);
    if (preset == null) {
      return current.copyWith(
        outputOrientation: orientation,
        presetSummary: null,
        presetNotes: const <String>[],
        recommendedIds: const <String>{},
      );
    }
    return current.copyWith(
      exportKind: _manualExportKindOverride
          ? current.exportKind
          : preset.exportKind,
      containerId: _manualContainerOverride
          ? current.containerId
          : preset.containerId,
      codecId: _manualCodecOverride ? current.codecId : preset.codecId,
      resolutionId: _manualResolutionOverride
          ? current.resolutionId
          : preset.resolutionId,
      frameRateId: _manualFrameRateOverride
          ? current.frameRateId
          : preset.frameRateId,
      audioFormatId: _manualAudioFormatOverride
          ? current.audioFormatId
          : preset.audioFormatId,
      audioBitrateId: _manualAudioBitrateOverride
          ? current.audioBitrateId
          : preset.audioBitrateId,
      outputOrientation: orientation,
      presetSummary: preset.summary,
      presetNotes: preset.notes,
      recommendedIds: preset.recommendedIds,
    );
  }

  bool _isHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  bool get _hasRemoteConfigured =>
      _isHttpUrl(_settings.workerBaseUrl) ||
      _isHttpUrl(_settings.cobaltBaseUrl);

  bool _looksLikeLocalDependencyFailure(String message) {
    final text = message.toLowerCase();
    return text.contains('yt-dlp') ||
        text.contains('ffmpeg') ||
        text.contains('no se encontró') ||
        text.contains('no se pudo iniciar');
  }

  _FallbackNotice? _fallbackNoticeFor(String message) {
    if (platform == EnginePlatform.web || platform == EnginePlatform.mobile) {
      return _FallbackNotice(
        message:
            'El motor remoto no respondió o no pudo procesar este enlace. '
            'No es posible instalar binarios nativos en ${platform == EnginePlatform.web ? 'Web' : 'móvil'}.',
        guidance: EngineStrategyPolicy.webFallbackGuidance,
      );
    }
    if (!supportsLocalDependencyInstall) return null;
    final remoteFailed = _hasRemoteConfigured;
    final missingLocal = _looksLikeLocalDependencyFailure(message);
    if (!missingLocal && !remoteFailed) return null;
    return _FallbackNotice(
      message: missingLocal
          ? 'El motor local necesita yt-dlp y FFmpeg. Puedes descargarlos e instalarlos en la carpeta de datos de Open Mux con verificación de integridad y versión.'
          : 'El motor remoto falló y el motor local no pudo completar la operación. Puedes reinstalar yt-dlp y FFmpeg en la carpeta de datos de Open Mux.',
      guidance: EngineStrategyPolicy.desktopInstallGuidance,
    );
  }

  void dismissEngineFallback() {
    if (state.engineFallbackMessage == null && state.fallbackGuidance.isEmpty) {
      return;
    }
    _emit(
      state.copyWith(
        engineFallbackMessage: null,
        fallbackGuidance: const <String>[],
      ),
    );
  }

  Future<void> retryInspection() async {
    final raw = state.urlDraft.trim();
    if (raw.isEmpty) return;
    await inspectUrl(raw);
  }

  void clearInspection() {
    _inspectionSequence++;
    _resetManualOverrides();
    _emit(
      state.copyWith(
        isInspecting: false,
        metadata: null,
        inspectedUri: null,
        inspectionError: null,
        actionError: null,
        presetSummary: null,
        presetNotes: const <String>[],
        recommendedIds: const <String>{},
        outputOrientation: OutputOrientation.original,
        flow: state.flow.reset(),
      ),
    );
  }

  /// Parsea y añade enlaces al lote, deduplicándolos frente al lote actual,
  /// las tareas existentes y la inspección en curso.
  BatchParseResult addBatchFromText(String raw) {
    final existing = <Uri>[
      ...state.batchLinks,
      ..._taskSourceUris(),
      if (state.inspectedUri != null) state.inspectedUri!,
    ];
    final result = _batchParser.parse(raw, existing: existing);
    if (result.accepted.isNotEmpty) {
      _emit(
        state.copyWith(
          batchLinks: List<Uri>.unmodifiable(<Uri>[
            ...state.batchLinks,
            ...result.accepted,
          ]),
          batchMessage: result.summary,
          actionError: null,
          actionMessage: null,
        ),
      );
    } else {
      _emit(
        state.copyWith(
          batchMessage: result.summary,
          actionError: result.invalid.isNotEmpty
              ? 'Se ignoraron ${result.invalid.length} entradas que no son enlaces http(s) válidos.'
              : null,
        ),
      );
    }
    return result;
  }

  void removeBatchLink(Uri uri) {
    final key = BatchUrlParser.normalizeKey(uri);
    final next = state.batchLinks
        .where((link) => BatchUrlParser.normalizeKey(link) != key)
        .toList(growable: false);
    if (next.length == state.batchLinks.length) return;
    _emit(
      state.copyWith(
        batchLinks: List<Uri>.unmodifiable(next),
        batchMessage: next.isEmpty
            ? 'El lote está vacío.'
            : '${next.length} ${next.length == 1 ? 'enlace en el lote' : 'enlaces en el lote'}.',
      ),
    );
  }

  void clearBatch() {
    if (state.batchLinks.isEmpty &&
        state.batchMessage == null &&
        state.actionError == null) {
      return;
    }
    _emit(
      state.copyWith(
        batchLinks: const <Uri>[],
        batchMessage: null,
        actionError: null,
      ),
    );
  }

  /// Añade un enlace recibido desde la hoja de compartir del sistema.
  void addSharedLink(Uri uri) {
    final result = _batchParser.parse(
      uri.toString(),
      existing: <Uri>[
        ...state.batchLinks,
        ..._taskSourceUris(),
        if (state.inspectedUri != null) state.inspectedUri!,
      ],
    );
    if (result.accepted.isEmpty) {
      _emit(
        state.copyWith(
          actionMessage:
              'El enlace compartido ya está en el lote o en la cola.',
        ),
      );
      return;
    }
    _emit(
      state.copyWith(
        batchLinks: List<Uri>.unmodifiable(<Uri>[
          ...state.batchLinks,
          ...result.accepted,
        ]),
        batchMessage:
            'Enlace compartido añadido al lote (${result.accepted.first.host}).',
        actionMessage: 'Enlace compartido recibido.',
      ),
    );
  }

  Future<void> _initializeShareIntent() async {
    if (_shareIntentInitialized || !_shareIntentGateway.isSupported) return;
    _shareIntentInitialized = true;
    _shareSubscription = _shareIntentGateway.links.listen(
      addSharedLink,
      onError: (_) {},
    );
    try {
      await _shareIntentGateway.initialize();
    } catch (_) {
      // Si la plataforma no permite recibir contenido compartido, se ignora.
    }
  }

  /// Lee el portapapeles de forma segura (sin bloquear el arranque).
  Future<String?> _readClipboardTextSafely() async {
    try {
      final text = await _clipboardGateway.readText().timeout(
        const Duration(seconds: 3),
      );
      return text;
    } catch (_) {
      return null;
    }
  }

  Future<void> checkClipboard() async {
    if (_disposed || !mounted) return;
    if (!_settings.clipboardAutoDetect) {
      if (state.clipboardSuggestion != null) {
        _emit(state.copyWith(clipboardSuggestion: null));
      }
      return;
    }
    final text = await _readClipboardTextSafely();
    if (_disposed || !mounted) return;
    final trimmed = (text ?? '').trim();
    final validation = _urlValidator.validate(trimmed);
    if (!validation.isValid) {
      if (state.clipboardSuggestion != null) {
        _emit(state.copyWith(clipboardSuggestion: null));
      }
      return;
    }
    final uri = BatchUrlParser.normalizeUri(validation.uri!);
    final key = BatchUrlParser.normalizeKey(uri);
    _lastClipboardUrl = uri.toString();

    final currentDraft = state.urlDraft.trim();
    final currentUri = currentDraft.isEmpty ? null : Uri.tryParse(currentDraft);
    final currentKey = currentUri == null
        ? null
        : BatchUrlParser.normalizeKey(currentUri);
    final knownKeys = <String>{
      ..._processedUrlKeys,
      ..._ignoredClipboardKeys,
      ...state.batchLinks.map(BatchUrlParser.normalizeKey),
      ..._taskSourceUris().map(BatchUrlParser.normalizeKey),
      if (state.inspectedUri != null)
        BatchUrlParser.normalizeKey(state.inspectedUri!),
      ?currentKey,
    };
    final suggestion = knownKeys.contains(key) ? null : uri.toString();
    if (suggestion != state.clipboardSuggestion) {
      _emit(state.copyWith(clipboardSuggestion: suggestion));
    }
  }

  Future<void> useClipboardSuggestion({bool inspect = true}) async {
    final suggestion = state.clipboardSuggestion;
    if (suggestion == null) return;
    _emit(
      state.copyWith(
        urlDraft: suggestion,
        clipboardSuggestion: null,
        actionError: null,
      ),
    );
    if (inspect) {
      await inspectUrl(suggestion);
    }
  }

  void dismissClipboardSuggestion() {
    final suggestion = state.clipboardSuggestion;
    if (suggestion == null) return;
    final parsed = Uri.tryParse(suggestion);
    if (parsed != null) {
      _ignoredClipboardKeys.add(BatchUrlParser.normalizeKey(parsed));
    }
    _emit(state.copyWith(clipboardSuggestion: null));
  }

  /// Pega el último enlace http(s) válido del portapapeles en el campo de
  /// origen. Devuelve el enlace colocado o `null` si no hay ninguno válido.
  Future<String?> pasteLastClipboardLink() async {
    final text = await _readClipboardTextSafely();
    if (_disposed || !mounted) return null;
    String? candidate;
    final trimmed = (text ?? '').trim();
    final validation = _urlValidator.validate(trimmed);
    if (validation.isValid) {
      candidate = BatchUrlParser.normalizeUri(validation.uri!).toString();
      _lastClipboardUrl = candidate;
    } else {
      candidate = state.clipboardSuggestion ?? _lastClipboardUrl;
    }
    if (candidate == null) {
      _emit(
        state.copyWith(
          actionError:
              'No hay ningún enlace http(s) válido en el portapapeles.',
        ),
      );
      return null;
    }
    _emit(
      state.copyWith(
        urlDraft: candidate,
        clipboardSuggestion: state.clipboardSuggestion == candidate
            ? null
            : state.clipboardSuggestion,
        actionError: null,
      ),
    );
    return candidate;
  }

  // ---------------------------------------------------------------------------
  // Selección de opciones
  // ---------------------------------------------------------------------------
  void selectExportKind(ExportKind kind) {
    if (state.exportKind == kind) return;
    _manualExportKindOverride = true;
    _emit(
      state.copyWith(
        exportKind: kind,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectOrientation(OutputOrientation orientation) {
    if (state.outputOrientation == orientation) return;
    _manualOrientationOverride = true;
    _emit(
      state.copyWith(
        outputOrientation: orientation,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectVideoContainer(String id) {
    final matrix = state.qualityMatrix;
    if (matrix == null) return;
    final option = matrix.containerById(id);
    if (option == null || !option.enabled || state.containerId == id) return;
    _manualContainerOverride = true;
    final container = option.option.container!;
    var codecId = state.codecId;
    final currentCodec = matrix.codecById(codecId);
    if (currentCodec == null ||
        !OutputCatalog.isContainerCompatible(
          container,
          currentCodec.option.videoCodec!,
        )) {
      final candidates = matrix.videoCodecs
          .where(
            (codec) =>
                codec.enabled &&
                OutputCatalog.isContainerCompatible(
                  container,
                  codec.option.videoCodec!,
                ),
          )
          .toList(growable: false);
      if (candidates.isNotEmpty) {
        codecId = _pickOption(candidates, const <String>[
          OutputCatalog.idH264,
          OutputCatalog.idVp9,
          OutputCatalog.idAv1,
        ]).option.id;
      }
    }
    _emit(
      state.copyWith(
        containerId: id,
        codecId: codecId,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectVideoCodec(String id) {
    final matrix = state.qualityMatrix;
    if (matrix == null) return;
    final option = matrix.codecById(id);
    if (option == null || !option.enabled || state.codecId == id) return;
    _manualCodecOverride = true;
    final codec = option.option.videoCodec!;
    final container = selectedContainer;
    if (container != null &&
        !OutputCatalog.isContainerCompatible(
          container.option.container!,
          codec,
        )) {
      final compatibleContainer = _pickCompatibleContainer(matrix, codec);
      if (compatibleContainer == null) {
        _emit(
          state.copyWith(
            actionError:
                '${codec.displayName} no es compatible con ${container.option.container!.displayName} y no hay otro contenedor habilitado.',
          ),
        );
        return;
      }
      _emit(
        state.copyWith(
          containerId: compatibleContainer.option.id,
          codecId: id,
          warningAcknowledged: false,
          actionError: null,
          actionMessage:
              'Contenedor cambiado a ${compatibleContainer.option.container!.displayName} para usar ${codec.displayName}.',
        ),
      );
      return;
    }
    _emit(
      state.copyWith(
        codecId: id,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  EvaluatedQualityOption? _pickCompatibleContainer(
    OutputQualityMatrix matrix,
    VideoCodec codec,
  ) {
    const preference = <String>[
      OutputCatalog.idMp4,
      OutputCatalog.idWebm,
      OutputCatalog.idMkv,
      OutputCatalog.idMov,
    ];
    for (final id in preference) {
      final option = matrix.containerById(id);
      if (option != null &&
          option.enabled &&
          OutputCatalog.isContainerCompatible(
            option.option.container!,
            codec,
          )) {
        return option;
      }
    }
    return null;
  }

  void selectResolution(String id) {
    final option = state.qualityMatrix?.resolutionById(id);
    if (option == null || !option.enabled || state.resolutionId == id) return;
    _manualResolutionOverride = true;
    _emit(
      state.copyWith(
        resolutionId: id,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectFrameRate(String id) {
    final option = state.qualityMatrix?.frameRateById(id);
    if (option == null || !option.enabled || state.frameRateId == id) return;
    _manualFrameRateOverride = true;
    _emit(
      state.copyWith(
        frameRateId: id,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectAudioFormat(String id) {
    final option = state.qualityMatrix?.audioFormatById(id);
    if (option == null || !option.enabled || state.audioFormatId == id) return;
    _manualAudioFormatOverride = true;
    _emit(
      state.copyWith(
        audioFormatId: id,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  void selectAudioBitrate(String id) {
    final option = state.qualityMatrix?.audioBitrateById(id);
    if (option == null || !option.enabled || state.audioBitrateId == id) return;
    _manualAudioBitrateOverride = true;
    _emit(
      state.copyWith(
        audioBitrateId: id,
        warningAcknowledged: false,
        actionError: null,
      ),
    );
  }

  /// Alias histórico para seleccionar el bitrate de audio.
  void selectMp3Bitrate(String id) => selectAudioBitrate(id);

  void setWarningAcknowledged(bool value) {
    final next = value && activeWarnings.isNotEmpty;
    if (state.warningAcknowledged == next) return;
    _emit(state.copyWith(warningAcknowledged: next, actionError: null));
  }

  // ---------------------------------------------------------------------------
  // Ajustes del motor
  // ---------------------------------------------------------------------------
  Future<void> applySettings(AppSettings next) async {
    final previous = _settings;
    _settings = next;
    if (_engineBuilder != null && next != previous && !_disposed) {
      if (_activeTaskId != null) {
        _pendingEngineSettings = next;
      } else {
        _swapEngine(next);
      }
    }
    if (!mounted || _disposed) return;
    _emit(
      state.copyWith(
        settings: next,
        clipboardSuggestion: next.clipboardAutoDetect
            ? state.clipboardSuggestion
            : null,
      ),
    );
    if (next.clipboardAutoDetect && !previous.clipboardAutoDetect) {
      unawaited(checkClipboard());
    }
  }

  void _swapEngine(AppSettings settings) {
    final builder = _engineBuilder;
    if (builder == null) return;
    final next = builder(settings);
    final previous = _engine;
    _engine = next;
    if (!identical(previous, next)) {
      unawaited(previous.dispose());
    }
  }

  // ---------------------------------------------------------------------------
  // Fallback de motor y descarga bajo demanda de yt-dlp/FFmpeg (escritorio)
  // ---------------------------------------------------------------------------

  /// Descarga, verifica e instala `yt-dlp` y `FFmpeg` en la carpeta de datos
  /// de la aplicación. Solo está disponible en escritorio; en Web/móvil
  /// devuelve el mensaje de alternativas sin intentar instalar binarios.
  Future<bool> installLocalDependencies({bool retryInspection = true}) async {
    if (_disposed || !mounted) return false;
    if (state.isInstallingDependencies) return false;
    if (!supportsLocalDependencyInstall) {
      final message = UnsupportedDependencyInstaller.unsupportedMessage;
      _emit(
        state.copyWith(
          installError: message,
          installMessage: message,
          engineFallbackMessage: message,
          fallbackGuidance: EngineStrategyPolicy.webFallbackGuidance,
        ),
      );
      return false;
    }

    const initial = DependencyInstallProgress(
      dependencyId: 'yt-dlp',
      phase: DependencyInstallPhase.preparing,
      fraction: 0,
      message: 'Preparando la descarga de yt-dlp y FFmpeg…',
    );
    _emit(
      state.copyWith(
        isInstallingDependencies: true,
        installProgress: initial,
        installMessage: initial.message,
        installError: null,
        actionError: null,
      ),
    );

    DependencyInstallResult result;
    try {
      result = await _dependencyInstaller.install(
        dependencyIds: const <String>['yt-dlp', 'ffmpeg'],
        onProgress: (progress) {
          if (_disposed || !mounted) return;
          _emit(
            state.copyWith(
              installProgress: progress,
              installMessage: progress.message,
            ),
          );
        },
      );
    } catch (error) {
      result = DependencyInstallResult(
        success: false,
        message:
            'No se pudieron instalar las dependencias: ${describeError(error)}',
      );
    }
    if (_disposed || !mounted) return result.success;

    if (!result.success) {
      _emit(
        state.copyWith(
          isInstallingDependencies: false,
          installError: result.message,
          installMessage: result.message,
          actionError: result.message,
        ),
      );
      return false;
    }

    if (_engineBuilder != null) {
      _swapEngine(_settings);
    }
    _emit(
      state.copyWith(
        isInstallingDependencies: false,
        installProgress: DependencyInstallProgress(
          dependencyId: 'dependencies',
          phase: DependencyInstallPhase.completed,
          fraction: 1,
          message: result.message,
        ),
        installMessage: result.message,
        installError: null,
        engineFallbackMessage: null,
        fallbackGuidance: const <String>[],
        actionError: null,
        actionMessage: result.message,
        flow: state.flow.fallbackResolved(),
      ),
    );

    if (retryInspection && state.metadata == null) {
      final draft = state.urlDraft.trim();
      if (draft.isNotEmpty) {
        await inspectUrl(draft);
      }
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // Inicio y ciclo de vida de tareas
  // ---------------------------------------------------------------------------
  ExportConfiguration? _buildExport() {
    if (exportKind == ExportKind.video) {
      final container = selectedContainer;
      final codec = selectedCodec;
      final resolution = selectedResolution;
      final frameRate = selectedFrameRate;
      if (container == null ||
          codec == null ||
          resolution == null ||
          frameRate == null) {
        return null;
      }
      final metadata = state.metadata;
      return VideoExportConfiguration(
        container: container.option.container!,
        codec: codec.option.videoCodec!,
        resolution: resolution.option,
        frameRate: frameRate.option,
        orientation: state.outputOrientation,
        sourceWidth: metadata?.resolvedWidth,
        sourceHeight: metadata?.resolvedHeight,
      );
    }
    final format = selectedAudioFormat;
    final bitrate = selectedAudioBitrate;
    if (format == null || bitrate == null) return null;
    return AudioExportConfiguration(
      format: format.option.audioFormat!,
      bitrateKbps: bitrate.option.bitrateKbps!,
    );
  }

  /// Valida todo y crea una tarea. Devuelve `false` si falta confirmación o datos.
  ///
  /// [outputPath] y [outputFileName] permiten respetar la ubicación y el
  /// nombre elegidos por el usuario antes de descargar.
  bool startProcessing({String? outputPath, String? outputFileName}) {
    final blockedReason = startBlockedReason;
    if (blockedReason != null) {
      _emit(state.copyWith(actionError: blockedReason));
      return false;
    }
    final metadata = state.metadata!;
    final sourceUri = state.inspectedUri!;
    final export = _buildExport();
    if (export == null) {
      _emit(
        state.copyWith(
          actionError: 'La configuración de salida seleccionada no es válida.',
        ),
      );
      return false;
    }

    final now = DateTime.now();
    final taskId = 'task-${now.microsecondsSinceEpoch}-${++_taskCounter}';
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
      engineName: _engine.name,
      durationSeconds: metadata.duration == null
          ? null
          : metadata.duration!.inMilliseconds / 1000,
      outputPath: outputPath,
      outputFileName: outputFileName,
    );

    _processedUrlKeys.add(BatchUrlParser.normalizeKey(sourceUri));
    _emit(
      state.copyWith(
        tasks: <ProcessingTask>[task, ...state.tasks],
        actionError: null,
        actionMessage: null,
        warningAcknowledged: false,
        engineFallbackMessage: null,
        fallbackGuidance: const <String>[],
        flow: state.flow.enqueued(),
      ),
    );
    _persistTasks();
    _pumpQueue();
    return true;
  }

  /// Pregunta ubicación y nombre del archivo antes de iniciar la descarga.
  ///
  /// Devuelve `true` si la tarea se añadió a la cola.
  Future<bool> startProcessingWithDialog(BuildContext context) async {
    final blockedReason = startBlockedReason;
    if (blockedReason != null) {
      _emit(state.copyWith(actionError: blockedReason));
      return false;
    }
    final metadata = state.metadata;
    final export = _buildExport();
    if (metadata == null || export == null) {
      _emit(
        state.copyWith(
          actionError: 'La configuración de salida seleccionada no es válida.',
        ),
      );
      return false;
    }
    final suggestedName = export.fileNameFor(metadata.title);
    final result = await showDialog<DownloadConfirmationResult>(
      context: context,
      builder: (_) => DownloadConfirmationDialog(
        controller: this,
        fileName: suggestedName,
        title: 'Guardar archivo',
        description:
            'Elige dónde guardar la descarga y con qué nombre antes de iniciar la tarea.',
        confirmLabel: 'Iniciar tarea',
      ),
    );
    if (result == null || _disposed || !mounted) return false;
    final folder = result.saveLocation?.trim();
    final outputPath = (folder == null || folder.isEmpty)
        ? null
        : p.join(folder, result.fileName);
    return startProcessing(
      outputPath: outputPath,
      outputFileName: result.fileName,
    );
  }

  /// Crea una tarea por cada enlace del lote actual con la configuración elegida.
  bool startBatchProcessing() {
    final blockedReason = batchStartBlockedReason;
    if (blockedReason != null) {
      _emit(state.copyWith(actionError: blockedReason));
      return false;
    }
    final export = _buildExport();
    if (export == null) {
      _emit(
        state.copyWith(
          actionError: 'La configuración de salida seleccionada no es válida.',
        ),
      );
      return false;
    }

    final baseTime = DateTime.now();
    final created = <ProcessingTask>[];
    for (var index = 0; index < state.batchLinks.length; index++) {
      final uri = state.batchLinks[index];
      final now = baseTime.add(Duration(microseconds: index));
      final taskId = 'task-${now.microsecondsSinceEpoch}-${++_taskCounter}';
      created.add(
        ProcessingTask(
          id: taskId,
          sourceUrl: uri.toString(),
          title: _titleFromUri(uri),
          export: export,
          status: ProcessingTaskStatus.queued,
          progress: 0,
          statusMessage: 'En cola…',
          createdAt: now,
          updatedAt: now,
          engineName: _engine.name,
        ),
      );
    }

    final merged = <ProcessingTask>[...state.tasks];
    for (final task in created) {
      merged.insert(0, task);
    }
    for (final uri in state.batchLinks) {
      _processedUrlKeys.add(BatchUrlParser.normalizeKey(uri));
    }
    _emit(
      state.copyWith(
        tasks: List<ProcessingTask>.unmodifiable(merged),
        batchLinks: const <Uri>[],
        batchMessage: null,
        actionError: null,
        actionMessage:
            '${created.length} ${created.length == 1 ? 'tarea añadida' : 'tareas añadidas'} a la cola.',
        warningAcknowledged: false,
        flow: state.flow.enqueued(),
      ),
    );
    _persistTasks();
    _pumpQueue();
    return true;
  }

  void _pumpQueue() {
    if (_disposed || !mounted || _activeTaskId != null) return;
    ProcessingTask? next;
    for (final task in state.tasks) {
      if (task.status == ProcessingTaskStatus.queued) {
        if (next == null || task.createdAt.isBefore(next.createdAt)) {
          next = task;
        }
      }
    }
    if (next == null) return;
    _activeTaskId = next.id;
    _runTask(next);
  }

  void _runTask(ProcessingTask task) {
    final taskId = task.id;
    if (!_updateTask(
      taskId,
      status: ProcessingTaskStatus.analyzing,
      progress: 0.01,
      statusMessage: 'Analizando contenido…',
    )) {
      _activeTaskId = null;
      _pumpQueue();
      return;
    }

    final engine = _engine;
    _runningEngine = engine;
    final request = ProcessingRequest(
      taskId: taskId,
      sourceUrl: task.sourceUrl,
      title: task.title,
      export: task.export,
      durationSeconds: task.durationSeconds,
      outputPath: task.outputPath,
      outputFileName: task.outputFileName,
    );

    final subscription = engine
        .process(request)
        .listen(
          (event) {
            if (_disposed || !mounted) return;
            final current = _taskById(taskId);
            if (current == null || current.status.isTerminal) return;

            switch (event) {
              case ProcessingProgress(
                :final progress,
                :final message,
                :final status,
              ):
                _updateTask(
                  taskId,
                  status: status,
                  progress: progress,
                  statusMessage: message,
                );
              case ProcessingCompleted(:final outputLocation):
                _completeTask(
                  taskId,
                  status: ProcessingTaskStatus.completed,
                  progress: 1,
                  statusMessage: 'Tarea completada.',
                  outputLocation: outputLocation,
                );
              case ProcessingFailed(:final message):
                _completeTask(
                  taskId,
                  status: ProcessingTaskStatus.failed,
                  statusMessage: 'La tarea falló.',
                  errorMessage: message,
                );
              case ProcessingCancelled(:final message):
                _completeTask(
                  taskId,
                  status: ProcessingTaskStatus.cancelled,
                  statusMessage: message,
                );
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (_disposed || !mounted) return;
            final current = _taskById(taskId);
            if (current == null || current.status.isTerminal) return;
            _completeTask(
              taskId,
              status: ProcessingTaskStatus.failed,
              statusMessage: 'La tarea falló.',
              errorMessage: describeError(error),
            );
          },
          onDone: () {
            _subscriptions.remove(taskId);
            if (_disposed || !mounted) return;
            if (_activeTaskId == taskId) {
              final current = _taskById(taskId);
              if (current != null && current.status.isActive) {
                _completeTask(
                  taskId,
                  status: ProcessingTaskStatus.failed,
                  statusMessage: 'La tarea falló.',
                  errorMessage: 'El motor finalizó sin completar la tarea.',
                );
              } else {
                _finishActive();
              }
            }
          },
          cancelOnError: false,
        );
    _subscriptions[taskId] = subscription;
  }

  void _completeTask(
    String taskId, {
    required ProcessingTaskStatus status,
    double? progress,
    required String statusMessage,
    String? errorMessage,
    String? outputLocation,
  }) {
    final updated = _updateTask(
      taskId,
      status: status,
      progress: progress,
      statusMessage: statusMessage,
      errorMessage: errorMessage,
      outputLocation: outputLocation,
      persist: true,
    );
    if (!updated) return;
    final task = _taskById(taskId);
    if (status == ProcessingTaskStatus.failed && errorMessage != null) {
      final fallback = _fallbackNoticeFor(errorMessage);
      if (fallback != null) {
        _emit(
          state.copyWith(
            engineFallbackMessage: fallback.message,
            fallbackGuidance: fallback.guidance,
            flow: state.flow.fallbackRequired(fallback.message),
          ),
        );
      } else {
        _emit(state.copyWith(flow: state.flow.taskFailed(errorMessage)));
      }
    }
    if (task != null &&
        (status == ProcessingTaskStatus.completed ||
            status == ProcessingTaskStatus.failed)) {
      _notifyTerminal(task);
    }
    _finishActive();
  }

  void _finishActive() {
    _activeTaskId = null;
    _runningEngine = null;
    final pending = _pendingEngineSettings;
    if (pending != null) {
      _pendingEngineSettings = null;
      _swapEngine(pending);
    }
    _pumpQueue();
  }

  void _notifyTerminal(ProcessingTask task) {
    if (!_settings.notificationsEnabled) return;
    final title = task.status == ProcessingTaskStatus.completed
        ? 'Tarea completada'
        : 'Tarea fallida';
    unawaited(_notificationGateway.notify(title: title, body: task.title));
  }

  Future<void> retryTask(String taskId) async {
    final task = _taskById(taskId);
    if (task == null || !task.status.canRetry) return;
    final now = DateTime.now();
    final next = ProcessingTask(
      id: task.id,
      sourceUrl: task.sourceUrl,
      title: task.title,
      export: task.export,
      status: ProcessingTaskStatus.queued,
      progress: 0,
      statusMessage: 'En cola…',
      createdAt: task.createdAt,
      updatedAt: now,
      engineName: _engine.name,
      durationSeconds: task.durationSeconds,
      outputPath: task.outputPath,
      outputFileName: task.outputFileName,
    );
    _replaceTask(next);
    _emit(
      state.copyWith(actionError: null, actionMessage: 'Tarea reencolada.'),
    );
    _persistTasks();
    _pumpQueue();
  }

  Future<void> cancelTask(String taskId) async {
    final task = _taskById(taskId);
    if (task == null || !task.status.isActive) return;

    if (task.status != ProcessingTaskStatus.queued) {
      final subscription = _subscriptions.remove(taskId);
      if (subscription != null) {
        try {
          await subscription.cancel();
        } catch (_) {
          // La cancelación local continúa aunque el stream haya fallado.
        }
      }
    }
    if (_disposed || !mounted) return;
    final cancelled = _updateTask(
      taskId,
      status: ProcessingTaskStatus.cancelled,
      statusMessage: 'Cancelada por el usuario.',
      persist: true,
    );
    try {
      final engine = _activeTaskId == taskId
          ? (_runningEngine ?? _engine)
          : _engine;
      await engine.cancel(taskId);
    } catch (_) {
      // La tarea ya está marcada como cancelada en la interfaz.
    }
    if (_activeTaskId == taskId) {
      _finishActive();
    } else if (cancelled) {
      _pumpQueue();
    }
  }

  void removeTask(String taskId) {
    final task = _taskById(taskId);
    if (task == null || !task.status.isTerminal) return;
    _emit(
      state.copyWith(
        tasks: state.tasks
            .where((candidate) => candidate.id != taskId)
            .toList(growable: false),
      ),
    );
    _persistTasks();
  }

  void clearFinishedTasks() {
    final next = state.tasks
        .where((task) => !task.status.isTerminal)
        .toList(growable: false);
    if (next.length == state.tasks.length) return;
    _emit(state.copyWith(tasks: List<ProcessingTask>.unmodifiable(next)));
    _persistTasks();
  }

  // ---------------------------------------------------------------------------
  // Acciones sobre resultados
  // ---------------------------------------------------------------------------
  Future<void> copyTaskOutput(String taskId) async {
    final task = _taskById(taskId);
    final location = task?.outputLocation;
    if (task == null || location == null || location.isEmpty) return;
    await _clipboardGateway.writeText(location);
    if (_disposed || !mounted) return;
    _emit(state.copyWith(actionMessage: 'Ubicación copiada al portapapeles.'));
  }

  Future<void> shareTaskOutput(String taskId) async {
    final task = _taskById(taskId);
    final location = task?.outputLocation;
    if (task == null || location == null || location.isEmpty) return;
    bool shared;
    if (_isRemoteLocation(location)) {
      shared = await _shareGateway.shareText(location, subject: task.title);
    } else if (_isLocalPath(location)) {
      shared = await _shareGateway.shareFile(location, text: task.title);
      if (!shared) {
        shared = await _shareGateway.shareText(location, subject: task.title);
      }
    } else {
      shared = await _shareGateway.shareText(location, subject: task.title);
    }
    if (_disposed || !mounted) return;
    if (shared) {
      _emit(state.copyWith(actionMessage: 'Resultado compartido.'));
    } else {
      _emit(
        state.copyWith(
          actionError:
              'No se pudo abrir la hoja de compartir en esta plataforma.',
        ),
      );
    }
  }

  Future<void> downloadTaskOutput(String taskId, BuildContext context) async {
    final task = _taskById(taskId);
    final location = task?.outputLocation;
    if (task == null || location == null || location.isEmpty) return;
    if (!_isRemoteLocation(location)) {
      _emit(
        state.copyWith(
          actionMessage: 'El archivo ya está guardado en: $location',
        ),
      );
      return;
    }
    final mimeType = _mimeTypeFor(task.export);
    final fileName = task.export.fileNameFor(task.title);
    if (!mounted || !context.mounted) return;
    final confirmation = await showDialog<DownloadConfirmationResult>(
      context: context,
      builder: (_) => DownloadConfirmationDialog(
        controller: this,
        fileName: fileName,
        confirmLabel: 'Descargar',
      ),
    );
    if (confirmation == null || _disposed || !mounted) return;
    try {
      final result = await _downloadGateway.downloadFromUrl(
        DownloadFromUrlRequest(
          url: Uri.parse(location),
          fileName: confirmation.fileName,
          saveLocation: confirmation.saveLocation,
          mimeType: mimeType,
        ),
      );
      if (_disposed || !mounted) return;
      if (result.success) {
        _emit(state.copyWith(actionMessage: result.message, actionError: null));
        if (result.location != null) {
          _notifyDownloadComplete(task.id, result.location!);
        }
      } else {
        _emit(state.copyWith(actionError: result.message, actionMessage: null));
      }
    } catch (error) {
      if (_disposed || !mounted) return;
      _emit(
        state.copyWith(
          actionError:
              'No se pudo descargar el resultado: ${describeError(error)}',
        ),
      );
    }
  }

  /// Abre la carpeta que contiene el archivo de salida de [taskId].
  Future<void> openTaskLocation(String taskId) async {
    final task = _taskById(taskId);
    final location = task?.outputLocation;
    if (task == null || location == null || location.isEmpty) return;
    final opened = await _downloadGateway.openContainingFolder(location);
    if (!_disposed && mounted) {
      if (opened) {
        _emit(state.copyWith(actionMessage: 'Abriendo ubicación: $location'));
      } else {
        _emit(
          state.copyWith(actionError: 'No se pudo abrir la carpeta: $location'),
        );
      }
    }
  }

  /// Actualiza la tarea con la ruta local descargada para que "Abrir
  /// ubicación" apunte al archivo real.
  void _notifyDownloadComplete(String taskId, String location) {
    if (_disposed || !mounted) return;
    final index = state.tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;
    final updated = state.tasks[index].copyWith(
      statusMessage: 'Descargado en: $location',
      outputLocation: location,
      updatedAt: DateTime.now(),
    );
    _replaceTask(updated, index: index);
    _persistTasks();
  }

  void clearActionFeedback() {
    if (state.actionError == null && state.actionMessage == null) return;
    _emit(state.copyWith(actionError: null, actionMessage: null));
  }

  static bool _isRemoteLocation(String location) =>
      location.startsWith('http://') || location.startsWith('https://');

  static bool _isLocalPath(String location) {
    if (location.startsWith('/')) return true;
    if (location.length >= 3 && location[1] == ':' && location[2] == '\\') {
      return true;
    }
    return location.contains('\\') && !location.contains('://');
  }

  static String _mimeTypeFor(ExportConfiguration export) {
    if (export is AudioExportConfiguration) {
      return switch (export.format) {
        AudioFormat.mp3 => 'audio/mpeg',
        AudioFormat.m4a => 'audio/mp4',
        AudioFormat.opus => 'audio/ogg',
      };
    }
    if (export is VideoExportConfiguration) {
      return switch (export.container) {
        VideoContainer.mp4 => 'video/mp4',
        VideoContainer.webm => 'video/webm',
        VideoContainer.mkv => 'video/x-matroska',
        VideoContainer.mov => 'video/quicktime',
      };
    }
    return 'application/octet-stream';
  }

  // ---------------------------------------------------------------------------
  // Persistencia y utilidades
  // ---------------------------------------------------------------------------
  Future<void> _loadPersistedTasks() async {
    if (_tasksLoaded || _disposed) return;
    _tasksLoaded = true;
    try {
      final loaded = await _taskRepository.loadTasks();
      if (_disposed || !mounted || loaded.isEmpty) return;
      final now = DateTime.now();
      final normalized = loaded
          .map((task) {
            if (!task.status.isActive) return task;
            return ProcessingTask(
              id: task.id,
              sourceUrl: task.sourceUrl,
              title: task.title,
              export: task.export,
              status: ProcessingTaskStatus.failed,
              progress: task.progress,
              statusMessage: 'La tarea falló.',
              errorMessage:
                  'La aplicación se cerró antes de completar la tarea. Puedes reintentarla.',
              createdAt: task.createdAt,
              updatedAt: now,
              engineName: task.engineName,
              durationSeconds: task.durationSeconds,
              outputPath: task.outputPath,
              outputFileName: task.outputFileName,
            );
          })
          .toList(growable: false);
      _emit(
        state.copyWith(tasks: List<ProcessingTask>.unmodifiable(normalized)),
      );
      if (loaded.any((task) => task.status.isActive)) {
        _persistTasks();
      }
    } catch (_) {
      // Una cola persistida corrupta no debe impedir iniciar la aplicación.
    }
  }

  void _persistTasks() {
    if (_disposed) return;
    final snapshot = List<ProcessingTask>.from(state.tasks);
    unawaited(_taskRepository.saveTasks(snapshot).catchError((_) {}));
  }

  ProcessingTask? _taskById(String taskId) {
    for (final task in state.tasks) {
      if (task.id == taskId) return task;
    }
    return null;
  }

  List<Uri> _taskSourceUris() {
    final uris = <Uri>[];
    for (final task in state.tasks) {
      final uri = Uri.tryParse(task.sourceUrl);
      if (uri != null) uris.add(uri);
    }
    return uris;
  }

  static String _titleFromUri(Uri uri) {
    final segments = uri.pathSegments
        .where((segment) => segment.trim().isNotEmpty)
        .toList(growable: false);
    var slug = segments.isNotEmpty
        ? Uri.decodeComponent(segments.last)
        : uri.host;
    slug = slug.replaceAll(RegExp(r'[-_+]+'), ' ').trim();
    if (slug.isEmpty) slug = uri.host;
    if (slug.isEmpty) slug = 'Contenido';
    return slug[0].toUpperCase() + slug.substring(1);
  }

  bool _updateTask(
    String taskId, {
    ProcessingTaskStatus? status,
    double? progress,
    String? statusMessage,
    String? errorMessage,
    String? outputLocation,
    bool persist = false,
  }) {
    if (_disposed || !mounted) return false;
    final index = state.tasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return false;
    final current = state.tasks[index];
    final nextStatus = status ?? current.status;
    if (!current.status.canTransitionTo(nextStatus)) return false;

    final nextTask = current.copyWith(
      status: nextStatus,
      progress: progress?.clamp(0.0, 1.0).toDouble(),
      statusMessage: statusMessage,
      errorMessage: errorMessage,
      outputLocation: outputLocation,
      updatedAt: DateTime.now(),
    );
    _replaceTask(nextTask, index: index);
    if (persist) _persistTasks();
    return true;
  }

  void _replaceTask(ProcessingTask task, {int? index}) {
    if (_disposed || !mounted) return;
    final position =
        index ?? state.tasks.indexWhere((item) => item.id == task.id);
    if (position == -1) return;
    final next = List<ProcessingTask>.from(state.tasks);
    next[position] = task;
    _emit(state.copyWith(tasks: List<ProcessingTask>.unmodifiable(next)));
  }

  void _emit(WorkspaceState next) {
    if (_disposed || !mounted) return;
    state = next;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final subscription in _subscriptions.values) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    final shareSubscription = _shareSubscription;
    _shareSubscription = null;
    if (shareSubscription != null) {
      unawaited(shareSubscription.cancel());
    }
    unawaited(_shareIntentGateway.dispose());
    unawaited(_engine.dispose());
    final client = _httpClient;
    if (client != null && _ownsHttpClient) {
      client.close();
    }
    super.dispose();
  }
}

class _FallbackNotice {
  const _FallbackNotice({required this.message, required this.guidance});

  final String message;
  final List<String> guidance;
}
