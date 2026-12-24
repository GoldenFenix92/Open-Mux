import 'package:flutter/material.dart';

import '../state/workspace_controller.dart';
import '../../../media/domain/engines/media_engine_adapter.dart';
import '../../../../core/widgets/section_card.dart';

/// Entrada de URL individual, lote de enlaces y sugerencia del portapapeles.
class UrlInputCard extends StatefulWidget {
  const UrlInputCard({
    super.key,
    required this.controller,
    this.showBatchInput = true,
  });

  final WorkspaceController controller;
  final bool showBatchInput;

  @override
  State<UrlInputCard> createState() => _UrlInputCardState();
}

class _UrlInputCardState extends State<UrlInputCard> {
  late final TextEditingController _textController;
  late final TextEditingController _batchController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.controller.urlDraft);
    _batchController = TextEditingController();
  }

  @override
  void dispose() {
    _textController.dispose();
    _batchController.dispose();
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

  Future<void> _useClipboardSuggestion() async {
    final suggestion = widget.controller.clipboardSuggestion;
    if (suggestion == null) return;
    _textController.text = suggestion;
    await widget.controller.useClipboardSuggestion();
  }

  Future<void> _pasteLastClipboardLink() async {
    final pasted = await widget.controller.pasteLastClipboardLink();
    if (!mounted || pasted == null) return;
    _textController.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
  }

  void _addBatch() {
    final raw = _batchController.text;
    final result = widget.controller.addBatchFromText(raw);
    if (result.accepted.isNotEmpty) {
      _batchController.clear();
    } else if (result.invalid.isEmpty && raw.trim().isNotEmpty) {
      // Todos los enlaces ya estaban en el lote o en la cola.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = widget.controller;

    return SectionCard(
      title: '1. Enlace de origen',
      subtitle:
          'Pega una URL http(s) o varios enlaces por lotes. Las plataformas compatibles dependen del motor configurado.',
      leadingIcon: Icons.link_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (controller.clipboardSuggestion != null) ...<Widget>[
            _ClipboardSuggestionBanner(
              url: controller.clipboardSuggestion!,
              onUse: _useClipboardSuggestion,
              onDismiss: controller.dismissClipboardSuggestion,
            ),
            const SizedBox(height: 12),
          ],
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
                      // Solo un campo realmente vacío ofrece pegar; cualquier
                      // texto (incluidos espacios en blanco) ofrece limpiar.
                      suffixIcon: value.text.isEmpty
                          ? IconButton(
                              key: const ValueKey('paste-clipboard-button'),
                              tooltip: 'Pegar último enlace del portapapeles',
                              onPressed: _pasteLastClipboardLink,
                              icon: const Icon(
                                Icons.content_paste_go_rounded,
                                size: 19,
                              ),
                            )
                          : IconButton(
                              key: const ValueKey('clear-url-button'),
                              tooltip: 'Limpiar enlace',
                              onPressed: _clear,
                              icon: const Icon(Icons.close_rounded, size: 19),
                            ),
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
                  controller.isInspecting ? 'Inspeccionando.' : 'Inspeccionar',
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
            _MessageBanner(
              icon: Icons.error_outline_rounded,
              background: scheme.errorContainer,
              foreground: scheme.onErrorContainer,
              text: controller.inspectionError!,
            ),
          ],
          if (controller.isInspecting) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Text(
              'Obteniendo metadatos del contenido.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.showBatchInput) ...<Widget>[
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 12),
            Text(
              'Lote de enlaces',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pega uno o varios enlaces por línea. Se normalizan y se descartan duplicados del lote y de la cola.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('batch-url-input'),
              controller: _batchController,
              keyboardType: TextInputType.multiline,
              minLines: 2,
              maxLines: 4,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                hintText:
                    'https://ejemplo.org/uno\nhttps://ejemplo.org/dos',
                prefixIcon: Padding(
                  padding: EdgeInsets.only(bottom: 26),
                  child: Icon(Icons.playlist_add_rounded),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('add-batch-button'),
                onPressed: _addBatch,
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const Text('Añadir al lote'),
              ),
            ),
            if (controller.batchMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                controller.batchMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (controller.batchLinks.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final uri in controller.batchLinks)
                    InputChip(
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Text(
                          uri.toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onDeleted: () => controller.removeBatchLink(uri),
                      deleteButtonTooltipMessage: 'Quitar del lote',
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: controller.clearBatch,
                  icon: const Icon(Icons.layers_clear_rounded, size: 18),
                  label: const Text('Vaciar lote'),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          _BackendNotice(
            icon: _engineIcon(controller),
            background: controller.isEngineUnconfigured
                ? scheme.errorContainer
                : scheme.primaryContainer,
            foreground: controller.isEngineUnconfigured
                ? scheme.onErrorContainer
                : scheme.onPrimaryContainer,
            text: controller.isEngineUnconfigured
                ? 'Motor activo: ${controller.backendName}. Configura la URL de tu Worker HTTP, Cobalt u OmniRoute en Ajustes para descargar videos reales en esta plataforma.'
                : 'Motor activo: ${controller.backendName}. El procesamiento real se realiza en el motor seleccionado; '
                      'Open Mux envía la solicitud, muestra el progreso y permite descargar, copiar o compartir el resultado.',
          ),
        ],
      ),
    );
  }

  static IconData _engineIcon(WorkspaceController controller) {
    return switch (controller.engineKind) {
      MediaEngineKind.local => Icons.computer_rounded,
      MediaEngineKind.cobalt => Icons.hub_outlined,
      MediaEngineKind.worker => Icons.cloud_done_outlined,
      MediaEngineKind.fallback => Icons.alt_route_rounded,
      MediaEngineKind.unconfigured => Icons.cloud_off_rounded,
    };
  }
}

class _ClipboardSuggestionBanner extends StatelessWidget {
  const _ClipboardSuggestionBanner({
    required this.url,
    required this.onUse,
    required this.onDismiss,
  });

  final String url;
  final VoidCallback onUse;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.content_paste_go_rounded,
            size: 19,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Enlace detectado en el portapapeles',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onTertiaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: <Widget>[
                    TextButton(
                      key: const ValueKey('use-clipboard-button'),
                      onPressed: onUse,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.onTertiaryContainer,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Colocar'),
                    ),
                    TextButton(
                      key: const ValueKey('dismiss-clipboard-button'),
                      onPressed: onDismiss,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.onTertiaryContainer,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Ignorar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({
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
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground,
                height: 1.35,
              ),
            ),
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
