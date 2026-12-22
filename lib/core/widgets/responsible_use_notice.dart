import 'package:flutter/material.dart';

/// Aviso técnico neutral sobre uso responsable y derechos de autor.
///
/// Se muestra en la interfaz (versión compacta y completa) y se replica en la
/// documentación del repositorio.
class ResponsibleUseNotice extends StatelessWidget {
  const ResponsibleUseNotice({super.key, this.compact = false});

  final bool compact;

  static const String shortText =
      'Uso responsable: descarga o procesa únicamente contenido propio o con autorización. '
      'Respeta los derechos de autor y los términos de las plataformas.';

  static const String fullText =
      'Open Mux es una herramienta técnica neutral de código abierto. No aloja contenido, '
      'no incluye anuncios, rastreadores ni funciones de monetización. Descarga o procesa '
      'únicamente contenido propio o para el que tengas autorización; respeta los derechos '
      'de autor y los términos de uso de cada plataforma. La persona usuaria es responsable '
      'del uso que haga de la aplicación.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.balance_outlined,
            size: compact ? 19 : 22,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!compact) ...<Widget>[
                  Text(
                    'Uso responsable',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  compact ? shortText : fullText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
