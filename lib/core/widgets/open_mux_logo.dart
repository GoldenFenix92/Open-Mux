import 'package:flutter/material.dart';

/// Logotipo oficial de Open Mux adaptado automáticamente al brillo del tema.
class OpenMuxLogo extends StatelessWidget {
  const OpenMuxLogo({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assetPath = isDark
        ? 'assets/branding/logo_dark.png'
        : 'assets/branding/logo_light.png';

    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          final scheme = Theme.of(context).colorScheme;
          return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(size * 0.28),
            ),
            child: Icon(
              Icons.alt_route_rounded,
              color: scheme.onPrimary,
              size: size * 0.56,
            ),
          );
        },
      ),
    );
  }
}
