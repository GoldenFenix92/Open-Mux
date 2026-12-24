import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';

/// Guarda las preferencias en `SharedPreferences` como JSON local.
class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository(this._preferences);

  static const String storageKey = 'open_mux.settings.v1';
  final SharedPreferences _preferences;

  @override
  Future<AppSettings> load({required AppSettings defaults}) async {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return defaults;
      return AppSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return defaults;
    }
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _preferences.setString(storageKey, jsonEncode(settings.toJson()));
  }
}

/// Repositorio en memoria para pruebas y como fallback sin plugins.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this._settings]);

  AppSettings? _settings;

  @override
  Future<AppSettings> load({required AppSettings defaults}) async =>
      _settings ?? defaults;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }
}
