import '../entities/app_settings.dart';

/// Persistencia de las preferencias del usuario (implementación local).
abstract interface class SettingsRepository {
  Future<AppSettings> load({required AppSettings defaults});

  Future<void> save(AppSettings settings);
}
