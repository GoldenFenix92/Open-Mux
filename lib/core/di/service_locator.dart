import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/hardware/data/hardware_capability_factory.dart';
import '../../features/hardware/domain/services/hardware_capability_service.dart';
import '../../features/media/data/engines/engine_coordinator.dart';
import '../../features/media/data/repositories/shared_preferences_task_repository.dart';
import '../../features/media/domain/repositories/task_repository.dart';
import '../../features/settings/data/dependency_service_factory.dart';
import '../../features/settings/data/repositories/shared_preferences_settings_repository.dart';
import '../../features/settings/domain/entities/app_settings.dart';
import '../../features/settings/domain/repositories/settings_repository.dart';
import '../../features/settings/presentation/state/settings_controller.dart';
import '../../features/workspace/presentation/state/workspace_controller.dart';
import '../../platform/clipboard/clipboard_gateway.dart';
import '../../platform/downloads/download_gateway.dart';
import '../../platform/notifications/notification_gateway.dart';
import '../../platform/process/process_runner.dart';
import '../../platform/share/share_gateway.dart';
import '../../platform/share/share_intent_gateway.dart';
import '../config/app_config.dart';
import '../security/integrity_verification_service.dart';
import '../theme/theme_config_service.dart';

/// Instancia global de `get_it` usada como contenedor de dependencias.
final GetIt getIt = GetIt.instance;

/// Dependencias construidas al arrancar la aplicación.
class AppDependencies {
  const AppDependencies({
    required this.config,
    required this.workspaceController,
    required this.settingsController,
    required this.engineCoordinator,
    required this.defaultSettings,
    required this.initialSettings,
    required this.processRunner,
    required this.downloadGateway,
    required this.clipboardGateway,
    required this.notificationGateway,
    required this.shareGateway,
    required this.shareIntentGateway,
    required this.hardwareService,
    required this.dependencyService,
    required this.settingsRepository,
    required this.taskRepository,
    required this.themeController,
    required this.integrityService,
  });

  final AppConfig config;
  final WorkspaceController workspaceController;
  final SettingsController settingsController;
  final EngineCoordinator engineCoordinator;
  final AppSettings defaultSettings;
  final AppSettings initialSettings;
  final ProcessRunner processRunner;
  final DownloadGateway downloadGateway;
  final ClipboardGateway clipboardGateway;
  final NotificationGateway notificationGateway;
  final ShareGateway shareGateway;
  final ShareIntentGateway shareIntentGateway;
  final HardwareCapabilityService hardwareService;
  final DependencyService dependencyService;
  final SettingsRepository settingsRepository;
  final TaskRepository taskRepository;
  final ThemeController themeController;
  final IntegrityVerificationService integrityService;
}

/// Construye e inyecta todas las dependencias de Open Mux.
///
/// Los adaptadores de plataforma se resuelven con importaciones condicionales,
/// de modo que Web nunca importa `dart:io`. Las URLs y tokens del worker/Cobalt
/// provienen de `--dart-define` o de Ajustes, nunca de valores hardcodeados.
Future<AppDependencies> setupServiceLocator({
  AppConfig? config,
  bool? isWeb,
  SharedPreferences? preferences,
  ProcessRunner? processRunner,
  http.Client? httpClient,
}) async {
  await getIt.reset();

  final resolvedConfig = config ?? AppConfig.fromEnvironment();
  final resolvedIsWeb = isWeb ?? kIsWeb;
  final prefs = preferences ?? await SharedPreferences.getInstance();

  final runner = processRunner ?? createProcessRunner();
  final downloads = createDownloadGateway();
  final clipboard = createClipboardGateway();
  final notifications = createNotificationGateway();
  final shareIntent = createShareIntentGateway();
  final share = createShareGateway();
  final hardware = createHardwareCapabilityService(processRunner: runner);
  final dependencies = createDependencyService(runner);
  final settingsRepository = SharedPreferencesSettingsRepository(prefs);
  final taskRepository = SharedPreferencesTaskRepository(prefs);

  final resolvedIsMobile =
      !resolvedIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  final coordinator = EngineCoordinator(
    config: resolvedConfig,
    processRunner: runner,
    downloadGateway: downloads,
    httpClient: httpClient,
    isWeb: resolvedIsWeb,
    isMobile: resolvedIsMobile,
  );

  final defaults = coordinator.defaultSettings;
  final initialSettings = await settingsRepository.load(defaults: defaults);
  final initialEngine = coordinator.build(initialSettings);

  late final WorkspaceController workspaceController;
  workspaceController = WorkspaceController(
    hardwareService: hardware,
    backend: initialEngine,
    engineBuilder: coordinator.build,
    settings: initialSettings,
    taskRepository: taskRepository,
    downloadGateway: downloads,
    clipboardGateway: clipboard,
    shareGateway: share,
    notificationGateway: notifications,
    shareIntentGateway: shareIntent,
    dependencyInstaller: coordinator.dependencyInstaller,
    httpClient: httpClient,
    isWeb: resolvedIsWeb,
    isMobile: resolvedIsMobile,
  );

  final settingsController = SettingsController(
    repository: settingsRepository,
    dependencyService: dependencies,
    defaults: defaults,
    initialSettings: initialSettings,
    onSettingsChanged: workspaceController.applySettings,
  );
  final themeService = ThemeConfigService(prefs);
  final themeController = ThemeController(service: themeService);
  final integrityService = IntegrityVerificationService(prefs);

  getIt
    ..registerSingleton<AppConfig>(resolvedConfig)
    ..registerSingleton<ProcessRunner>(runner)
    ..registerSingleton<DownloadGateway>(downloads)
    ..registerSingleton<ClipboardGateway>(clipboard)
    ..registerSingleton<NotificationGateway>(notifications)
    ..registerSingleton<ShareGateway>(share)
    ..registerSingleton<ShareIntentGateway>(shareIntent)
    ..registerSingleton<HardwareCapabilityService>(hardware)
    ..registerSingleton<DependencyService>(dependencies)
    ..registerSingleton<SettingsRepository>(settingsRepository)
    ..registerSingleton<TaskRepository>(taskRepository)
    ..registerSingleton<EngineCoordinator>(coordinator)
    ..registerSingleton<WorkspaceController>(workspaceController)
    ..registerSingleton<SettingsController>(settingsController)
    ..registerSingleton<ThemeConfigService>(themeService)
    ..registerSingleton<ThemeController>(themeController)
    ..registerSingleton<IntegrityVerificationService>(integrityService);

  return AppDependencies(
    config: resolvedConfig,
    workspaceController: workspaceController,
    settingsController: settingsController,
    engineCoordinator: coordinator,
    defaultSettings: defaults,
    initialSettings: initialSettings,
    processRunner: runner,
    downloadGateway: downloads,
    clipboardGateway: clipboard,
    notificationGateway: notifications,
    shareGateway: share,
    shareIntentGateway: shareIntent,
    hardwareService: hardware,
    dependencyService: dependencies,
    settingsRepository: settingsRepository,
    taskRepository: taskRepository,
    themeController: themeController,
    integrityService: integrityService,
  );
}
