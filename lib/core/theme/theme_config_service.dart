import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modo de tema configurable por el usuario.
enum AppThemeModeOption {
  system('Automático (sistema)'),
  light('Claro (Light)'),
  dark('Oscuro (Dark)'),
  custom('Personalizado');

  const AppThemeModeOption(this.label);
  final String label;

  static AppThemeModeOption fromId(String? raw) {
    for (final item in AppThemeModeOption.values) {
      if (item.name == raw) return item;
    }
    return AppThemeModeOption.system;
  }
}

/// Variantes de color predefinidas para modo Light y Dark.
enum ThemeVariant {
  teal('Esmeralda / Teal', Color(0xFF0F766E), Brightness.light),
  blue('Azul Cobalto', Color(0xFF1D4ED8), Brightness.light),
  amber('Ámbar Cálido', Color(0xFFB45309), Brightness.light),
  graphite('Grafito Neutro', Color(0xFF374151), Brightness.light),
  tealDark('Esmeralda Nocturno', Color(0xFF14B8A6), Brightness.dark),
  indigoDark('Índigo Nocturno', Color(0xFF60A5FA), Brightness.dark),
  amberDark('Ámbar Nocturno', Color(0xFFF59E0B), Brightness.dark),
  graphiteDark('Grafito Nocturno', Color(0xFF9CA3AF), Brightness.dark);

  const ThemeVariant(this.label, this.seedColor, this.brightness);

  final String label;
  final Color seedColor;
  final Brightness brightness;

  static List<ThemeVariant> get lightVariants => ThemeVariant.values
      .where((v) => v.brightness == Brightness.light)
      .toList(growable: false);

  static List<ThemeVariant> get darkVariants => ThemeVariant.values
      .where((v) => v.brightness == Brightness.dark)
      .toList(growable: false);

  static ThemeVariant fromId(String? raw, {required ThemeVariant fallback}) {
    for (final item in ThemeVariant.values) {
      if (item.name == raw) return item;
    }
    return fallback;
  }
}

/// Paleta editable elemento por elemento para el modo Personalizado.
@immutable
class CustomThemeColors {
  const CustomThemeColors({
    this.isDarkBase = true,
    this.background = const Color(0xFF0F1419),
    this.surface = const Color(0xFF182028),
    this.sidebar = const Color(0xFF131A21),
    this.primary = const Color(0xFF14B8A6),
    this.textPrimary = const Color(0xFFF1F5F9),
    this.textSecondary = const Color(0xFF94A3B8),
    this.border = const Color(0xFF2B3642),
    this.success = const Color(0xFF22C55E),
    this.warning = const Color(0xFFF59E0B),
    this.error = const Color(0xFFEF4444),
  });

  factory CustomThemeColors.lightDefaults() => const CustomThemeColors(
    isDarkBase: false,
    background: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    sidebar: Color(0xFFF1F5F9),
    primary: Color(0xFF0F766E),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    border: Color(0xFFCBD5E1),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  factory CustomThemeColors.darkDefaults() => const CustomThemeColors();

  final bool isDarkBase;
  final Color background;
  final Color surface;
  final Color sidebar;
  final Color primary;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color success;
  final Color warning;
  final Color error;

  /// Relación de contraste WCAG 2.1 entre [foreground] y [bg].
  static double contrastRatio(Color foreground, Color bg) {
    final l1 = foreground.computeLuminance();
    final l2 = bg.computeLuminance();
    final brightest = math.max(l1, l2);
    final darkest = math.min(l1, l2);
    return (brightest + 0.05) / (darkest + 0.05);
  }

  double get textOnBackgroundContrast => contrastRatio(textPrimary, background);
  double get textOnSurfaceContrast => contrastRatio(textPrimary, surface);
  bool get hasAcceptableContrast =>
      textOnBackgroundContrast >= 4.5 && textOnSurfaceContrast >= 4.5;

  CustomThemeColors copyWith({
    bool? isDarkBase,
    Color? background,
    Color? surface,
    Color? sidebar,
    Color? primary,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return CustomThemeColors(
      isDarkBase: isDarkBase ?? this.isDarkBase,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      sidebar: sidebar ?? this.sidebar,
      primary: primary ?? this.primary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'is_dark_base': isDarkBase,
    'background': background.toARGB32(),
    'surface': surface.toARGB32(),
    'sidebar': sidebar.toARGB32(),
    'primary': primary.toARGB32(),
    'text_primary': textPrimary.toARGB32(),
    'text_secondary': textSecondary.toARGB32(),
    'border': border.toARGB32(),
    'success': success.toARGB32(),
    'warning': warning.toARGB32(),
    'error': error.toARGB32(),
  };

  factory CustomThemeColors.fromJson(Map<String, dynamic> json) {
    final defaults = CustomThemeColors.darkDefaults();
    Color readColor(String key, Color fallback) {
      final raw = json[key];
      return raw is int ? Color(raw) : fallback;
    }

    return CustomThemeColors(
      isDarkBase: json['is_dark_base'] as bool? ?? defaults.isDarkBase,
      background: readColor('background', defaults.background),
      surface: readColor('surface', defaults.surface),
      sidebar: readColor('sidebar', defaults.sidebar),
      primary: readColor('primary', defaults.primary),
      textPrimary: readColor('text_primary', defaults.textPrimary),
      textSecondary: readColor('text_secondary', defaults.textSecondary),
      border: readColor('border', defaults.border),
      success: readColor('success', defaults.success),
      warning: readColor('warning', defaults.warning),
      error: readColor('error', defaults.error),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CustomThemeColors &&
        other.isDarkBase == isDarkBase &&
        other.background == background &&
        other.surface == surface &&
        other.sidebar == sidebar &&
        other.primary == primary &&
        other.textPrimary == textPrimary &&
        other.textSecondary == textSecondary &&
        other.border == border &&
        other.success == success &&
        other.warning == warning &&
        other.error == error;
  }

  @override
  int get hashCode => Object.hash(
    isDarkBase,
    background,
    surface,
    sidebar,
    primary,
    textPrimary,
    textSecondary,
    border,
    success,
    warning,
    error,
  );
}

/// Estado persistente del sistema de temas.
@immutable
class ThemeConfigState {
  const ThemeConfigState({
    this.mode = AppThemeModeOption.system,
    this.lightVariant = ThemeVariant.teal,
    this.darkVariant = ThemeVariant.tealDark,
    this.customColors = const CustomThemeColors(),
  });

  final AppThemeModeOption mode;
  final ThemeVariant lightVariant;
  final ThemeVariant darkVariant;
  final CustomThemeColors customColors;

  ThemeConfigState copyWith({
    AppThemeModeOption? mode,
    ThemeVariant? lightVariant,
    ThemeVariant? darkVariant,
    CustomThemeColors? customColors,
  }) {
    return ThemeConfigState(
      mode: mode ?? this.mode,
      lightVariant: lightVariant ?? this.lightVariant,
      darkVariant: darkVariant ?? this.darkVariant,
      customColors: customColors ?? this.customColors,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'mode': mode.name,
    'light_variant': lightVariant.name,
    'dark_variant': darkVariant.name,
    'custom_colors': customColors.toJson(),
  };

  factory ThemeConfigState.fromJson(Map<String, dynamic> json) {
    final rawCustom = json['custom_colors'];
    return ThemeConfigState(
      mode: AppThemeModeOption.fromId(json['mode'] as String?),
      lightVariant: ThemeVariant.fromId(
        json['light_variant'] as String?,
        fallback: ThemeVariant.teal,
      ),
      darkVariant: ThemeVariant.fromId(
        json['dark_variant'] as String?,
        fallback: ThemeVariant.tealDark,
      ),
      customColors: rawCustom is Map
          ? CustomThemeColors.fromJson(Map<String, dynamic>.from(rawCustom))
          : const CustomThemeColors(),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ThemeConfigState &&
        other.mode == mode &&
        other.lightVariant == lightVariant &&
        other.darkVariant == darkVariant &&
        other.customColors == customColors;
  }

  @override
  int get hashCode =>
      Object.hash(mode, lightVariant, darkVariant, customColors);
}

/// Servicio persistente para guardar y cargar la configuración de temas.
class ThemeConfigService {
  const ThemeConfigService(this._preferences);

  static const String storageKey = 'open_mux.theme_config.v1';
  final SharedPreferences _preferences;

  ThemeConfigState load() {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return const ThemeConfigState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ThemeConfigState.fromJson(decoded);
      }
      if (decoded is Map) {
        return ThemeConfigState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Si el JSON guardado está dañado, se vuelve a los valores por defecto.
    }
    return const ThemeConfigState();
  }

  Future<void> save(ThemeConfigState config) async {
    await _preferences.setString(storageKey, jsonEncode(config.toJson()));
  }
}

/// Controlador Riverpod del tema activo.
class ThemeController extends StateNotifier<ThemeConfigState> {
  ThemeController({ThemeConfigService? service, ThemeConfigState? initial})
    : _service = service,
      super(initial ?? service?.load() ?? const ThemeConfigState());

  final ThemeConfigService? _service;

  Future<void> setMode(AppThemeModeOption mode) async {
    state = state.copyWith(mode: mode);
    await _service?.save(state);
  }

  Future<void> setLightVariant(ThemeVariant variant) async {
    state = state.copyWith(lightVariant: variant);
    await _service?.save(state);
  }

  Future<void> setDarkVariant(ThemeVariant variant) async {
    state = state.copyWith(darkVariant: variant);
    await _service?.save(state);
  }

  Future<void> updateCustomColors(CustomThemeColors colors) async {
    state = state.copyWith(
      mode: AppThemeModeOption.custom,
      customColors: colors,
    );
    await _service?.save(state);
  }

  Future<void> restoreCustomDefaults({bool? darkBase}) async {
    final useDark = darkBase ?? state.customColors.isDarkBase;
    final defaults = useDark
        ? CustomThemeColors.darkDefaults()
        : CustomThemeColors.lightDefaults();
    await updateCustomColors(defaults);
  }
}

final StateNotifierProvider<ThemeController, ThemeConfigState>
themeControllerProvider =
    StateNotifierProvider<ThemeController, ThemeConfigState>(
      (ref) => ThemeController(),
    );
