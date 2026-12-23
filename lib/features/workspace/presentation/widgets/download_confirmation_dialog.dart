import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../state/workspace_controller.dart';

/// Resultado del diálogo de confirmación de descarga.
class DownloadConfirmationResult {
  const DownloadConfirmationResult({
    required this.fileName,
    this.saveLocation,
  });

  final String fileName;

  /// Carpeta elegida por el usuario; `null` si la plataforma no permite
  /// elegir ubicación (Web) o se usa la carpeta por defecto.
  final String? saveLocation;
}

/// Diálogo que pregunta al usuario dónde guardar el archivo y con qué nombre
/// antes de iniciar una descarga real.
class DownloadConfirmationDialog extends StatefulWidget {
  const DownloadConfirmationDialog({
    super.key,
    required this.controller,
    required this.fileName,
    this.title = 'Guardar descarga',
    this.description =
        'Antes de descargar, elige dónde guardar el archivo y con qué nombre.',
    this.confirmLabel = 'Descargar',
  });

  final WorkspaceController controller;

  /// Nombre de archivo propuesto inicialmente.
  final String fileName;
  final String title;
  final String description;
  final String confirmLabel;

  @override
  State<DownloadConfirmationDialog> createState() =>
      _DownloadConfirmationDialogState();
}

class _DownloadConfirmationDialogState
    extends State<DownloadConfirmationDialog> {
  late final TextEditingController _locationController;
  late final TextEditingController _fileNameController;
  bool _loadingLocations = true;
  String? _suggestedLocation;

  bool get _canChooseLocation =>
      widget.controller.downloadGateway.supportsLocalFiles;

  String? get _fileNameError {
    final name = _fileNameController.text.trim();
    if (name.isEmpty) return null;
    if (RegExp(r'[<>:"/\\|?*\x00-\x1F]').hasMatch(name)) {
      return 'El nombre no puede contener < > : " / \\ | ? *';
    }
    if (name == '.' || name == '..') return 'Nombre de archivo no válido.';
    return null;
  }

  bool get _canConfirm =>
      _fileNameController.text.trim().isNotEmpty &&
      _fileNameError == null &&
      (!_canChooseLocation ||
          _locationController.text.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController();
    _fileNameController = TextEditingController(text: widget.fileName);
    _suggest();
  }

  @override
  void dispose() {
    _locationController.dispose();
    _fileNameController.dispose();
    super.dispose();
  }

  Future<void> _suggest() async {
    if (_canChooseLocation) {
      final gateway = widget.controller.downloadGateway;
      String? resolved;
      try {
        resolved = await gateway.resolveOutputPath(widget.fileName);
      } catch (_) {
        resolved = null;
      }
      final fallbackFolders = gateway.suggestedFolders();
      final suggested = resolved != null
          ? p.dirname(resolved)
          : (fallbackFolders.isNotEmpty ? fallbackFolders.first : null);
      if (mounted && suggested != null) {
        setState(() {
          _suggestedLocation = suggested;
          _locationController.text = suggested;
        });
      }
    }
    if (mounted) setState(() => _loadingLocations = false);
  }

  Future<void> _pickFolder() async {
    final suggested = _locationController.text.trim();
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _FolderPickerDialog(
        initialPath: suggested.isNotEmpty ? suggested : _suggestedLocation,
        commonPaths: widget.controller.downloadGateway.suggestedFolders(),
      ),
    );
    if (selected != null && selected.isNotEmpty && mounted) {
      setState(() => _locationController.text = selected);
    }
  }

  void _confirm() {
    final fileName = _fileNameController.text.trim();
    final location = _locationController.text.trim();
    Navigator.of(context).pop(
      DownloadConfirmationResult(
        fileName: fileName,
        saveLocation: _canChooseLocation && location.isNotEmpty
            ? location
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final commonFolders = _canChooseLocation
        ? widget.controller.downloadGateway.suggestedFolders()
        : const <String>[];

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Ubicación de guardado',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (_loadingLocations)
              const LinearProgressIndicator()
            else if (_canChooseLocation) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const ValueKey('download-location-field'),
                      controller: _locationController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Carpeta de destino',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _pickFolder,
                    icon: const Icon(Icons.folder_open_rounded, size: 18),
                    label: const Text('Examinar'),
                  ),
                ],
              ),
              if (commonFolders.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final folder in commonFolders)
                      ActionChip(
                        label: Text(
                          p.basename(folder),
                          overflow: TextOverflow.ellipsis,
                        ),
                        tooltip: folder,
                        onPressed: () =>
                            setState(() => _locationController.text = folder),
                      ),
                  ],
                ),
              ],
            ] else
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'El navegador elegirá la carpeta de descargas por defecto.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Nombre del archivo',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('download-filename-field'),
              controller: _fileNameController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'nombre_del_archivo.mp4',
                border: const OutlineInputBorder(),
                isDense: true,
                errorText: _fileNameError,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          key: const ValueKey('download-confirm-button'),
          onPressed: _canConfirm ? _confirm : null,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Selector simple de carpeta para escritorio (muestra rutas comunes).
class _FolderPickerDialog extends StatefulWidget {
  const _FolderPickerDialog({
    this.initialPath,
    required this.commonPaths,
  });

  final String? initialPath;
  final List<String> commonPaths;

  @override
  State<_FolderPickerDialog> createState() => _FolderPickerDialogState();
}

class _FolderPickerDialogState extends State<_FolderPickerDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPath ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Elegir carpeta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _controller,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Ruta de la carpeta',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          if (widget.commonPaths.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'Rutas comunes',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final path in widget.commonPaths)
                  ActionChip(
                    label: Text(
                      path,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    onPressed: () => setState(() => _controller.text = path),
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _controller.text.trim().isNotEmpty
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          child: const Text('Seleccionar'),
        ),
      ],
    );
  }
}
