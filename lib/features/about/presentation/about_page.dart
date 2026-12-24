import 'package:flutter/material.dart';

import '../../../core/widgets/paypal_donate_dialog.dart';
import '../../workspace/presentation/state/workspace_controller.dart';
import '../../../core/widgets/responsible_use_notice.dart';
import '../../../core/widgets/section_card.dart';

/// Pantalla informativa: uso responsable, licencia, backend y arquitectura.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;

        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Acerca de Open Mux',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Herramienta y sitio web open source para inspeccionar, descargar y convertir contenido multimedia, '
                    'con análisis de hardware y alertas de rendimiento en Web.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const ResponsibleUseNotice(),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Licencia MIT',
                    leadingIcon: Icons.gavel_rounded,
                    child: Text(
                      'Open Mux se distribuye bajo la licencia MIT. Puedes usar, copiar, modificar y redistribuir '
                      'el código, incluyendo uso comercial, siempre que se conserve el aviso de copyright y de licencia. '
                      'El software se entrega «tal cual», sin garantías. Consulta el archivo LICENSE del repositorio.',
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Backend de procesamiento',
                    leadingIcon: Icons.hub_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Backend activo: ${controller.backendName}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'El motor activo procesa los enlaces mediante el adaptador seleccionado (local, worker HTTP, Cobalt u OmniRoute). '
                          'Open Mux envía la URL y la configuración de salida, muestra el progreso y permite reintentar, cancelar, descargar, copiar o compartir el resultado. '
                          'Puedes cambiar de motor o ajustar la cadena de fallback en Ajustes:',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.45,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            'flutter run -d chrome --dart-define=OPEN_MUX_WORKER_URL=https://tu-worker.example',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontFamily: 'monospace',
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'En Web el navegador no puede ejecutar binarios nativos (FFmpeg/yt-dlp) ni eludir CORS; '
                          'por eso el procesamiento real se delega en un worker o Cobalt, o en el motor local de escritorio. '
                          'La guía de ejecución y el backend opcional con Docker están en README.md y la carpeta backend/.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Créditos y apoyo',
                    leadingIcon: Icons.favorite_outline_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Desarrollado por GoldenFenix.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Open Mux es software libre y gratuito. Si te resulta útil y deseas apoyar su desarrollo de forma opcional, puedes hacerlo por PayPal. El apoyo es totalmente voluntario y no desbloquea funciones.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SelectableText(
                          'PayPal: thelionblack92@gmail.com',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonalIcon(
                          key: const ValueKey('about-paypal-donate-button'),
                          onPressed: () => PayPalDonateDialog.show(context),
                          icon: const Icon(Icons.volunteer_activism_rounded),
                          label: const Text(
                            'Donar con PayPal (\$1–\$10 o personalizado)',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Open source y privacidad',
                    leadingIcon: Icons.verified_user_outlined,
                    child: Text(
                      'Sin anuncios, sin rastreadores, sin analítica invasiva y sin funcionalidades de monetización. '
                      'La aplicación no incluye marcas comerciales ni logos de terceros. Toda la lógica de dominio '
                      'y la interfaz viven en este repositorio bajo licencia MIT.',
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Arquitectura modular',
                    leadingIcon: Icons.account_tree_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final item in const <String>[
                          'Motor local: yt-dlp --dump-single-json / --progress-template y FFmpeg -progress pipe:1; Deno es opcional.',
                          'Worker HTTP autohospedado con token Bearer y Cobalt autohospedado con Api-Key; ambos configurables en Ajustes.',
                          'Cadena de fallback con reintento ordenado, cola FIFO persistente, deduplicación por lotes, reintento y cancelación.',
                          'Plataforma: get_it para inyección de dependencias, Riverpod (StateNotifier) para estado e importaciones condicionales para mantener Web libre de dart:io.',
                          'Capacidades: hardware/códecs reales (navigator.mediaCapabilities en Web y ffmpeg -encoders en escritorio) con alertas de renderizado Web.',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Icon(
                                    Icons.circle,
                                    size: 5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          'Documentación detallada: README.md, docs/ARCHITECTURE.md, docs/WORKER_PROTOCOL.md y docs/TESTING.md.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
