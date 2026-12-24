import 'package:flutter/material.dart';

/// Insignia visual para el estado de una opción de calidad.
class QualityStatusBadge extends StatelessWidget {
  const QualityStatusBadge({
    super.key,
    required this.enabled,
    required this.requiresWarning,
    this.compact = false,
  });

  final bool enabled;
  final bool requiresWarning;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    final String label;
    final IconData icon;
    final Color background;
    final Color foreground;

    if (!enabled) {
      label = 'Bloqueada';
      icon = Icons.lock_outline_rounded;
      background = theme.colorScheme.errorContainer;
      foreground = theme.colorScheme.onErrorContainer;
    } else if (requiresWarning) {
      label = 'Advertencia';
      icon = Icons.warning_amber_rounded;
      background = brightness == Brightness.dark
          ? const Color(0xFF4D3A00)
          : const Color(0xFFFFF3CD);
      foreground = brightness == Brightness.dark
          ? const Color(0xFFFFD66B)
          : const Color(0xFF7A4F01);
    } else {
      label = 'Habilitada';
      icon = Icons.check_circle_outline_rounded;
      background = brightness == Brightness.dark
          ? const Color(0xFF0B3B2E)
          : const Color(0xFFD1FAE5);
      foreground = brightness == Brightness.dark
          ? const Color(0xFF8CE9C5)
          : const Color(0xFF065F46);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: compact ? 13 : 15, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
