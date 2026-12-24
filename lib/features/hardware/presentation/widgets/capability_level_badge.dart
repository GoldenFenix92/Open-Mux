import 'package:flutter/material.dart';

import '../../domain/entities/hardware_profile.dart';

/// Insignia del nivel de capacidad de hardware calculado.
class CapabilityLevelBadge extends StatelessWidget {
  const CapabilityLevelBadge({
    super.key,
    required this.level,
    this.large = false,
    this.showPrefix = true,
  });

  final HardwareCapabilityLevel level;
  final bool large;
  final bool showPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    final Color background;
    final Color foreground;
    switch (level) {
      case HardwareCapabilityLevel.low:
        background = dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
        foreground = dark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);
      case HardwareCapabilityLevel.medium:
        background = dark ? const Color(0xFF1E3A5F) : const Color(0xFFDBEAFE);
        foreground = dark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
      case HardwareCapabilityLevel.high:
        background = dark ? const Color(0xFF0B3B2E) : const Color(0xFFD1FAE5);
        foreground = dark ? const Color(0xFF8CE9C5) : const Color(0xFF065F46);
      case HardwareCapabilityLevel.extreme:
        background = dark ? const Color(0xFF3B2A66) : const Color(0xFFEDE9FE);
        foreground = dark ? const Color(0xFFC4B5FD) : const Color(0xFF5B21B6);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 9,
        vertical: large ? 7 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.speed_rounded, size: large ? 18 : 15, color: foreground),
          const SizedBox(width: 5),
          Text(
            showPrefix ? 'Capacidad ${level.label}' : level.label,
            style:
                (large
                        ? theme.textTheme.labelLarge
                        : theme.textTheme.labelSmall)
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
