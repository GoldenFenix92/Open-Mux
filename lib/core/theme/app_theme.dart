import 'package:flutter/material.dart';

import 'theme_config_service.dart';

/// Extensión de tema para colores semánticos y de barra lateral.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.sidebarBackground,
    required this.success,
    required this.warning,
    required this.error,
  });

  final Color sidebarBackground;
  final Color success;
  final Color warning;
  final Color error;

  @override
  AppSemanticColors copyWith({
    Color? sidebarBackground,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return AppSemanticColors(
      sidebarBackground: sidebarBackground ?? this.sidebarBackground,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  AppSemanticColors lerp(
    covariant ThemeExtension<AppSemanticColors>? other,
    double t,
  ) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      sidebarBackground:
          Color.lerp(sidebarBackground, other.sidebarBackground, t) ??
          sidebarBackground,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      error: Color.lerp(error, other.error, t) ?? error,
    );
  }
}

/// Tema visual de Open Mux (Material 3: Light, Dark, variantes y Personalizado).
abstract final class AppTheme {
  static const Color seedColor = Color(0xFF0F766E);

  static ThemeData light([ThemeVariant variant = ThemeVariant.teal]) =>
      _buildVariant(variant.seedColor, Brightness.light);

  static ThemeData dark([ThemeVariant variant = ThemeVariant.tealDark]) =>
      _buildVariant(variant.seedColor, Brightness.dark);

  static ThemeData custom(CustomThemeColors custom) {
    final brightness = custom.isDarkBase ? Brightness.dark : Brightness.light;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: custom.primary,
      brightness: brightness,
    );
    final onPrimary = custom.primary.computeLuminance() > 0.45
        ? Colors.black
        : Colors.white;
    final scheme = baseScheme.copyWith(
      primary: custom.primary,
      onPrimary: onPrimary,
      surface: custom.surface,
      onSurface: custom.textPrimary,
      onSurfaceVariant: custom.textSecondary,
      surfaceContainerLowest: custom.background,
      outlineVariant: custom.border,
      error: custom.error,
    );
    return _assembleTheme(
      scheme: scheme,
      scaffoldBackground: custom.background,
      semantic: AppSemanticColors(
        sidebarBackground: custom.sidebar,
        success: custom.success,
        warning: custom.warning,
        error: custom.error,
      ),
    );
  }

  static ({ThemeData light, ThemeData dark, ThemeMode mode}) resolve(
    ThemeConfigState config,
  ) {
    switch (config.mode) {
      case AppThemeModeOption.system:
        return (
          light: light(config.lightVariant),
          dark: dark(config.darkVariant),
          mode: ThemeMode.system,
        );
      case AppThemeModeOption.light:
        return (
          light: light(config.lightVariant),
          dark: dark(config.darkVariant),
          mode: ThemeMode.light,
        );
      case AppThemeModeOption.dark:
        return (
          light: light(config.lightVariant),
          dark: dark(config.darkVariant),
          mode: ThemeMode.dark,
        );
      case AppThemeModeOption.custom:
        final customTheme = custom(config.customColors);
        return (
          light: customTheme,
          dark: customTheme,
          mode: config.customColors.isDarkBase
              ? ThemeMode.dark
              : ThemeMode.light,
        );
    }
  }

  static ThemeData _buildVariant(Color seed, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final isDark = brightness == Brightness.dark;
    return _assembleTheme(
      scheme: scheme,
      scaffoldBackground: scheme.surfaceContainerLowest,
      semantic: AppSemanticColors(
        sidebarBackground: scheme.surface,
        success: isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A),
        warning: isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
        error: scheme.error,
      ),
    );
  }

  static ThemeData _assembleTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required AppSemanticColors semantic,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
      extensions: <ThemeExtension<dynamic>>[semantic],
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}
