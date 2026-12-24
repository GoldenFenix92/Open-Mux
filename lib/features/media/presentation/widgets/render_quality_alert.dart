import 'package:flutter/material.dart';

import '../../../workspace/presentation/state/workspace_controller.dart';

/// Alerta reutilizable de calidad de renderizado.
///
/// Cuando [isWeb] es `true` muestra el aviso específico para navegadores y
/// recomendaciones concretas; en escritorio/móvil presenta la advertencia
/// equivalente para opciones exigentes. Incluye la confirmación consciente que
/// el controlador exige antes de iniciar la tarea.
class RenderQualityAlert extends StatelessWidget {
  const RenderQualityAlert({
    super.key,
    required this.warnings,
    required this.isWeb,
    required this.acknowledged,
    required this.onAcknowledgedChanged,
  });

  final List<QualityWarningItem> warnings;
  final bool isWeb;
  final bool acknowledged;
  final ValueChanged<bool> onAcknowledgedChanged;

  List<String> get _suggestions {
    if (isWeb) {
      return const <String>[
        'Reduce la resolución (por ejemplo, a 720p o 480p) o la tasa de cuadros a 30 fps.',
        'Elige una salida más ligera: MP4 o WebM y MP3 de 128 a 256 kbps.',
        'Cierra pestañas y aplicaciones pesadas antes de iniciar el proceso.',
        'Para 2K/4K, 8K, 120 fps o trabajos largos, usa el cliente de escritorio o un worker de procesamiento dedicado.',
      ];
    }
    return const <String>[
      'Vigila el uso de CPU/RAM y la temperatura del dispositivo durante el proceso.',
      'Si notas lentitud, reduce la resolución, la tasa de cuadros o el bitrate.',
      'Cierra otras aplicaciones exigentes antes de iniciar la tarea.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brightness = theme.brightness;

    final Color background;
    final Color foreground;
    final Color border;
    final IconData icon;

    if (isWeb) {
      background = scheme.errorContainer;
      foreground = scheme.onErrorContainer;
      border = scheme.error.withValues(alpha: 0.45);
      icon = Icons.warning_amber_rounded;
    } else {
      background = brightness == Brightness.dark
          ? const Color(0xFF3D2E00)
          : const Color(0xFFFFF8E1);
      foreground = brightness == Brightness.dark
          ? const Color(0xFFFFD66B)
          : const Color(0xFF6B4F00);
      border = brightness == Brightness.dark
          ? const Color(0xFFFFD66B)
          : const Color(0xFFE0B84C);
      icon = Icons.info_outline_rounded;
    }

    final title = isWeb
        ? 'Alerta de calidad de renderizado en Web'
        : 'Advertencia de calidad de renderizado';
    final introduction = isWeb
        ? 'Has elegido opciones exigentes para ejecutarse dentro del navegador. '
              'Renderizar o codificar en Web compite por la RAM y la CPU de la pestaña: '
              'puede provocar lentitud, alto consumo de memoria o que la pestaña deje de responder.'
        : 'Has seleccionado opciones que requieren precaución según el hardware detectado. '
              'El proceso puede consumir más recursos de lo habitual o tardar más.';

    return Container(
      key: const ValueKey('render-quality-alert'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: foreground, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            introduction,
            style: theme.textTheme.bodySmall?.copyWith(
              color: foreground,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          for (final warning in warnings)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Icon(Icons.circle, size: 6, color: foreground),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          warning.title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          warning.reason,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: foreground,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 2),
          Text(
            'Recomendaciones',
            style: theme.textTheme.labelLarge?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (final suggestion in _suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.arrow_right_rounded,
                      size: 18,
                      color: foreground,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      suggestion,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: foreground,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              key: const ValueKey('render-quality-ack'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: acknowledged,
              onChanged: (value) => onAcknowledgedChanged(value ?? false),
              activeColor: foreground,
              checkColor: background,
              title: Text(
                isWeb
                    ? 'Entiendo los riesgos de rendimiento en el navegador y deseo continuar'
                    : 'Entiendo las advertencias y deseo continuar',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
