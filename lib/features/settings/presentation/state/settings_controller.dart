import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_utils.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/dependency_status.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/services/dependency_service.dart';

/// Proveedor Riverpod de los ajustes y del estado de dependencias.
final StateNotifierProvider<SettingsController, SettingsState>
settingsControllerProvider =
    StateNotifierProvider<SettingsController, SettingsState>(
      (ref) => throw UnimplementedError(
        'settingsControllerProvider debe sobrescribirse en ProviderScope.',
      ),
    );

/// Estado de la pantalla de Ajustes.
@immutable
class SettingsState {
  const SettingsState({
    required this.settings,
    this.dependencies,
    this.dependenciesChecked = false,
    this.isLoadingDependencies = false,
    this.dependencyError,
    this.isUpdatingExtractor = false,
    this.isSaving = false,
    this.message,
  });

  final AppSettings settings;
  final DependencyReport? dependencies;
  final bool dependenciesChecked;
  final bool isLoadingDependencies;
  final String? dependencyError;
  final bool isUpdatingExtractor;
  final bool isSaving;
  final String? message;

  bool get canUpdateExtractor {
    final extractor = dependencies?.extractor;
    return extractor != null &&
        extractor.isAvailable &&
        extractor.canUpdate &&
        !isUpdatingExtractor;
  }

  SettingsState copyWith({
    AppSettings? settings,
    Object? dependencies = _unset,
    bool? dependenciesChecked,
    bool? isLoadingDependencies,
    Object? dependencyError = _unset,
    bool? isUpdatingExtractor,
    bool? isSaving,
    Object? message = _unset,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,
      dependencies: identical(dependencies, _unset)
          ? this.dependencies
          : dependencies as DependencyReport?,
      dependenciesChecked: dependenciesChecked ?? this.dependenciesChecked,
      isLoadingDependencies:
          isLoadingDependencies ?? this.isLoadingDependencies,
      dependencyError: identical(dependencyError, _unset)
          ? this.dependencyError
          : dependencyError as String?,
      isUpdatingExtractor: isUpdatingExtractor ?? this.isUpdatingExtractor,
      isSaving: isSaving ?? this.isSaving,
      message: identical(message, _unset) ? this.message : message as String?,
    );
  }
}

const Object _unset = Object();

/// Controlador de ajustes: motor, worker, Cobalt y dependencias locales.
class SettingsController extends StateNotifier<SettingsState> {
  SettingsController({
    required SettingsRepository repository,
    required DependencyService dependencyService,
    required AppSettings defaults,
    required AppSettings initialSettings,
    required Future<void> Function(AppSettings settings) onSettingsChanged,
  }) : _repository = repository,
       _dependencyService = dependencyService,
       _defaults = defaults,
       _onSettingsChanged = onSettingsChanged,
       super(SettingsState(settings: initialSettings));

  final SettingsRepository _repository;
  final DependencyService _dependencyService;
  final AppSettings _defaults;
  final Future<void> Function(AppSettings settings) _onSettingsChanged;
  bool _disposed = false;

  AppSettings get defaults => _defaults;

  Future<void> updateSettings(AppSettings next) async {
    if (_disposed) return;
    if (next == state.settings) {
      _emit(state.copyWith(message: 'No hay cambios que guardar.'));
      return;
    }
    _emit(state.copyWith(settings: next, isSaving: true, message: null));
    try {
      await _repository.save(next);
      await _onSettingsChanged(next);
      if (_disposed) return;
      _emit(state.copyWith(isSaving: false));
    } catch (error) {
      if (_disposed) return;
      _emit(
        state.copyWith(
          isSaving: false,
          message:
              'No se pudieron guardar los ajustes: ${describeError(error)}',
        ),
      );
    }
  }

  Future<void> setEngineMode(MediaEngineMode mode) =>
      updateSettings(state.settings.copyWith(engineMode: mode));

  Future<void> setFallbackEnabled(bool value) =>
      updateSettings(state.settings.copyWith(fallbackEnabled: value));

  Future<void> setNotificationsEnabled(bool value) =>
      updateSettings(state.settings.copyWith(notificationsEnabled: value));

  Future<void> setClipboardAutoDetect(bool value) =>
      updateSettings(state.settings.copyWith(clipboardAutoDetect: value));

  Future<void> resetToDefaults() => updateSettings(_defaults);

  /// Comprueba dependencias una sola vez (se invoca al abrir Ajustes).
  Future<void> ensureDependenciesChecked() async {
    if (_disposed || state.dependenciesChecked || state.isLoadingDependencies) {
      return;
    }
    await refreshDependencies();
  }

  Future<void> refreshDependencies() async {
    if (_disposed || state.isLoadingDependencies) return;
    _emit(state.copyWith(isLoadingDependencies: true, dependencyError: null));
    try {
      final report = await _dependencyService.check();
      if (_disposed) return;
      _emit(
        state.copyWith(
          dependencies: report,
          isLoadingDependencies: false,
          dependenciesChecked: true,
        ),
      );
    } catch (error) {
      if (_disposed) return;
      _emit(
        state.copyWith(
          isLoadingDependencies: false,
          dependenciesChecked: true,
          dependencyError: describeError(error),
        ),
      );
    }
  }

  Future<void> updateExtractor() async {
    if (_disposed || state.isUpdatingExtractor) return;
    _emit(state.copyWith(isUpdatingExtractor: true, message: null));
    try {
      final result = await _dependencyService.updateExtractor();
      if (_disposed) return;
      _emit(
        state.copyWith(isUpdatingExtractor: false, message: result.message),
      );
      if (result.success) {
        await refreshDependencies();
      }
    } catch (error) {
      if (_disposed) return;
      _emit(
        state.copyWith(
          isUpdatingExtractor: false,
          message:
              'No se pudo actualizar el extractor: ${describeError(error)}',
        ),
      );
    }
  }

  void clearMessage() {
    if (state.message == null) return;
    _emit(state.copyWith(message: null));
  }

  void _emit(SettingsState next) {
    if (_disposed || !mounted) return;
    state = next;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}
