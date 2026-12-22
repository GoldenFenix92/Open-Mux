import 'package:flutter/material.dart';

import '../state/workspace_controller.dart';
import 'section_card.dart';

/// Entrada de URL con validación, inspección y aviso del backend activo.
class UrlInputCard extends StatefulWidget {
  const UrlInputCard({super.key, required this.controller});

  final WorkspaceController controller;

  @override
  State<UrlInputCard> createState() => _UrlInputCardState();
}

class _UrlInputCardState extends State<UrlInputCard> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.controller.urlDraft);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _inspect() {
    FocusScope.of(context).unfocus();
    widget.controller.inspectUrl(_textController.text);
  }

  void _clear() {
    _textController.clear();
    widget.controller.updateUrlDraft('');
    widget.controller.clearInspection();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = widget.controller;

    return SectionCard(
      title: '1. Enlace de origen',
      subtitle:
          'Pega una URL http(s). Las plataformas compatibles dependen del backend configurado.',
      leadingIcon: Icons.link_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 560;
              final field = ValueListenableBuilder<TextEditingValue>(
                valueListenable: _textController,
                builder: (context, value, child) {
                  return TextField(
                    controller: _textController,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: controller.updateUrlDraft,
                    onSubmitted: (_) => _inspect(),
                    decoration: InputDecoration(
                      hintText: 'https://ejemplo.org/contenido',
                      prefixIcon: const Icon(Icons.public_rounded),
                      suffixIcon: value.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Limpiar enlace',
                              onPressed: _clear,
                              icon: const Icon(Icons.close_rounded, size: 19),
                            )
                          : null,
                    ),
                  );
                },
              );

              final button = FilledButton.icon(
                onPressed: controller.isInspecting ? null : _inspect,
                icon: controller.isInspecting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search_rounded),
                label: Text(
                  controller.isInspecting ? 'Inspeccionando…' : 'Inspeccionar',
                ),
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    field,
                    const SizedBox(height: 10),
                    button,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: field),
                  const SizedBox(width: 10),
                  button,
                ],
              );
            },
          ),
          if (controller.inspectionError != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.inspectionError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onErrorContainer,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (controller.isInspecting) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Text(
              'Obteniendo metadatos del contenido…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (controller.isDemoBackend)
            _BackendNotice(
              icon: Icons.science_outlined,
              background: scheme.secondaryContainer,
              foreground: scheme.onSecondaryContainer,
              text:
                  'Backend activo: ${controller.backendName}. Las tareas simulan el progreso y no descargan ni transcodifican archivos reales. '
                  'Compila con --dart-define=OPEN_MUX_WORKER_URL=https://tu-worker para conectar el procesamiento real.',
            )
          else
            _BackendNotice(
              icon: Icons.cloud_done_outlined,
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              text:
                  'Backend activo: ${controller.backendName}. El worker externo realiza la extracción y transcodificación; '
                  'esta interfaz solo envía la solicitud y muestra el progreso.',
            ),
        ],
      ),
    );
  }
}

class _BackendNotice extends StatelessWidget {
  const _BackendNotice({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.text,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 19, color: foreground),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
