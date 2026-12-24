import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/section_card.dart';
import '../domain/entities/app_settings.dart';
import '../domain/entities/dependency_status.dart';
import 'state/settings_controller.dart';
import 'widgets/security_settings_card.dart';
import 'widgets/theme_settings_card.dart';

/// Ajustes de motores, worker/Cobalt y estado de dependencias locales.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _workerUrl;
  late final TextEditingController _workerToken;
  late final TextEditingController _cobaltUrl;
  late final TextEditingController _cobaltToken;

  bool _obscureWorkerToken = true;
  bool _obscureCobaltToken = true;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsControllerProvider).settings;
    _workerUrl = TextEditingController(text: settings.workerBaseUrl);
    _workerToken = TextEditingController(text: settings.workerToken);
    _cobaltUrl = TextEditingController(text: settings.cobaltBaseUrl);
    _cobaltToken = TextEditingController(text: settings.cobaltToken);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(settingsControllerProvider.notifier)
            .ensureDependenciesChecked();
      }
    });
  }

  @override
  void dispose() {
    _workerUrl.dispose();
    _workerToken.dispose();
    _cobaltUrl.dispose();
    _cobaltToken.dispose();
    super.dispose();
  }

  void _syncControllers(AppSettings settings) {
    _workerUrl.text = settings.workerBaseUrl;
    _workerToken.text = settings.workerToken;
    _cobaltUrl.text = settings.cobaltBaseUrl;
    _cobaltToken.text = settings.cobaltToken;
  }

  static bool _isValidHttpUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  String? _validate(AppSettings current) {
    final workerUrl = _workerUrl.text.trim();
    final cobaltUrl = _cobaltUrl.text.trim();
    if (current.engineMode == MediaEngineMode.worker &&
        !_isValidHttpUrl(workerUrl)) {
      return 'El modo Worker requiere una URL http(s) válida.';
    }
    if (current.engineMode == MediaEngineMode.cobalt &&
        !_isValidHttpUrl(cobaltUrl)) {
      return 'El modo Cobalt requiere una URL http(s) válida.';
    }
    if (workerUrl.isNotEmpty && !_isValidHttpUrl(workerUrl)) {
      return 'La URL del worker no es válida. Usa http:// o https:// con un host.';
    }
    if (cobaltUrl.isNotEmpty && !_isValidHttpUrl(cobaltUrl)) {
      return 'La URL de Cobalt no es válida. Usa http:// o https:// con un host.';
    }
    return null;
  }

  Future<void> _save() async {
    final state = ref.read(settingsControllerProvider);
    final next = state.settings.copyWith(
      workerBaseUrl: _workerUrl.text.trim(),
      workerToken: _workerToken.text.trim(),
      cobaltBaseUrl: _cobaltUrl.text.trim(),
      cobaltToken: _cobaltToken.text.trim(),
    );
    final error = _validate(next);
    if (error != null) {
      setState(() => _validationError = error);
      return;
    }
    setState(() => _validationError = null);
    await ref.read(settingsControllerProvider.notifier).updateSettings(next);
  }

  Future<void> _resetDefaults() async {
    final controller = ref.read(settingsControllerProvider.notifier);
    await controller.resetToDefaults();
    if (!mounted) return;
    _syncControllers(ref.read(settingsControllerProvider).settings);
    setState(() => _validationError = null);
  }

  String _chainSummary(AppSettings settings) {
    final parts = <String>[];
    // La cadena se calcula con las mismas reglas que EngineCoordinator.
    final hasWorker = _isValidHttpUrl(settings.workerBaseUrl);
    final hasCobalt = _isValidHttpUrl(settings.cobaltBaseUrl);
    if (settings.engineMode == MediaEngineMode.auto) {
      if (!kIsWeb) parts.add('Local (escritorio)');
      if (hasWorker) parts.add('Worker HTTP');
      if (hasCobalt) parts.add('Cobalt');
    } else {
      parts.add(settings.engineMode.label);
      if (settings.fallbackEnabled) {
        if (settings.engineMode != MediaEngineMode.worker && hasWorker) {
          parts.add('Worker HTTP');
        }
        if (settings.engineMode != MediaEngineMode.cobalt && hasCobalt) {
          parts.add('Cobalt');
        }
        if (settings.engineMode != MediaEngineMode.local && !kIsWeb) {
          parts.add('Local (escritorio)');
        }
      }
    }
    return parts.join(' → ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = ref.read(settingsControllerProvider.notifier);
    final state = ref.watch(settingsControllerProvider);
    final settings = state.settings;

    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;
        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Ajustes',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Configura el motor de extracción, las conexiones autohospedadas y las dependencias locales. '
                    'No se incluyen claves ni servicios de terceros: todo se guarda en este dispositivo.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SectionCard(
                    title: 'Motor de procesamiento',
                    subtitle:
                        'Elige cómo se inspeccionan y procesan los enlaces.',
                    leadingIcon: Icons.alt_route_rounded,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        DropdownButtonFormField<MediaEngineMode>(
                          key: ValueKey<MediaEngineMode>(settings.engineMode),
                          initialValue: settings.engineMode,
                          decoration: const InputDecoration(
                            labelText: 'Modo del motor',
                            prefixIcon: Icon(
                              Icons.settings_input_component_rounded,
                            ),
                          ),
                          items: <DropdownMenuItem<MediaEngineMode>>[
                            for (final mode in MediaEngineMode.values)
                              DropdownMenuItem<MediaEngineMode>(
                                value: mode,
                                child: Text(mode.label),
                              ),
                          ],
                          onChanged: (mode) {
                            if (mode == null) return;
                            controller.setEngineMode(mode);
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          settings.engineMode.description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Fallback entre motores'),
                          subtitle: const Text(
                            'Si el motor principal falla, intenta los siguientes configurados y por último la demo.',
                          ),
                          value: settings.fallbackEnabled,
                          onChanged: controller.setFallbackEnabled,
                        ),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.4,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.call_split_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Cadena configurada: ${_chainSummary(settings)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Worker HTTP autohospedado',
                    subtitle:
                        'API compatible con yt-dlp + FFmpeg. El token se envía como Bearer.',
                    leadingIcon: Icons.dns_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          controller: _workerUrl,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'URL base del worker',
                            hintText: 'https://worker.ejemplo.org',
                            prefixIcon: Icon(Icons.link_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _workerToken,
                          obscureText: _obscureWorkerToken,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: 'Token de acceso (opcional)',
                            prefixIcon: const Icon(Icons.key_rounded),
                            suffixIcon: IconButton(
                              tooltip: _obscureWorkerToken
                                  ? 'Mostrar token'
                                  : 'Ocultar token',
                              onPressed: () => setState(
                                () =>
                                    _obscureWorkerToken = !_obscureWorkerToken,
                              ),
                              icon: Icon(
                                _obscureWorkerToken
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    title: 'Cobalt autohospedado',
                    subtitle:
                        'Pasarela de descarga opcional. Se envía como cabecera Api-Key.',
                    leadingIcon: Icons.hub_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          controller: _cobaltUrl,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'URL base de Cobalt',
                            hintText: 'https://cobalt.ejemplo.org',
                            prefixIcon: Icon(Icons.link_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _cobaltToken,
                          obscureText: _obscureCobaltToken,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: 'Api Key de Cobalt (opcional)',
                            prefixIcon: const Icon(Icons.key_rounded),
                            suffixIcon: IconButton(
                              tooltip: _obscureCobaltToken
                                  ? 'Mostrar clave'
                                  : 'Ocultar clave',
                              onPressed: () => setState(
                                () =>
                                    _obscureCobaltToken = !_obscureCobaltToken,
                              ),
                              icon: Icon(
                                _obscureCobaltToken
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Cobalt no expone metadatos nativos; Open Mux sintetiza la información básica a partir de la URL. '
                          'Para descargas por lotes o conversión a MP3/AV1 se recomienda el worker o el motor local.',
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
                    title: 'Comportamiento',
                    leadingIcon: Icons.tune_rounded,
                    child: Column(
                      children: <Widget>[
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Detectar enlaces en el portapapeles',
                          ),
                          subtitle: const Text(
                            'Sugiere un enlace http(s) copiado recientemente sin inspeccionarlo automáticamente.',
                          ),
                          value: settings.clipboardAutoDetect,
                          onChanged: controller.setClipboardAutoDetect,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Notificar al finalizar tareas'),
                          subtitle: const Text(
                            'Usa las notificaciones del sistema o del navegador si están permitidas.',
                          ),
                          value: settings.notificationsEnabled,
                          onChanged: controller.setNotificationsEnabled,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _DependencyCard(state: state),
                  if (_validationError != null ||
                      state.message != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (_validationError != null)
                            ? scheme.errorContainer
                            : scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            _validationError != null
                                ? Icons.error_outline_rounded
                                : Icons.info_outline_rounded,
                            size: 18,
                            color: _validationError != null
                                ? scheme.onErrorContainer
                                : scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _validationError ?? state.message!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: _validationError != null
                                    ? scheme.onErrorContainer
                                    : scheme.onSecondaryContainer,
                                height: 1.4,
                              ),
                            ),
                          ),
                          if (_validationError == null && state.message != null)
                            IconButton(
                              tooltip: 'Cerrar',
                              visualDensity: VisualDensity.compact,
                              onPressed: controller.clearMessage,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.end,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: state.isSaving ? null : _resetDefaults,
                        icon: const Icon(Icons.restart_alt_rounded),
                        label: const Text('Restablecer valores'),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('save-settings-button'),
                        onPressed: state.isSaving ? null : _save,
                        icon: state.isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: const Text('Guardar ajustes'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const ThemeSettingsCard(),
                  const SizedBox(height: 16),
                  const SecuritySettingsCard(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DependencyCard extends StatelessWidget {
  const _DependencyCard({required this.state});

  final SettingsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = state.dependencies;

    return SectionCard(
      title: 'Dependencias',
      subtitle:
          'Estado de yt-dlp, FFmpeg y Deno para el motor local de escritorio.',
      leadingIcon: Icons.build_circle_outlined,
      trailing: IconButton(
        tooltip: 'Comprobar de nuevo',
        onPressed: state.isLoadingDependencies
            ? null
            : () => ProviderScope.containerOf(
                context,
              ).read(settingsControllerProvider.notifier).refreshDependencies(),
        icon: state.isLoadingDependencies
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (state.dependencyError != null)
            Text(
              'No se pudieron comprobar las dependencias: ${state.dependencyError}',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            )
          else if (report == null)
            Text(
              state.isLoadingDependencies
                  ? 'Comprobando dependencias…'
                  : 'Aún no se han comprobado las dependencias.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else ...<Widget>[
            for (final status in report.statuses) ...<Widget>[
              _DependencyRow(status: status),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            Text(
              report.platformNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const ValueKey('update-extractor-button'),
                  onPressed: state.canUpdateExtractor
                      ? () => ProviderScope.containerOf(context)
                            .read(settingsControllerProvider.notifier)
                            .updateExtractor()
                      : null,
                  icon: state.isUpdatingExtractor
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.system_update_alt_rounded),
                  label: Text(
                    state.isUpdatingExtractor
                        ? 'Actualizando yt-dlp…'
                        : 'Actualizar extractor (yt-dlp -U)',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DependencyRow extends StatelessWidget {
  const _DependencyRow({required this.status});

  final DependencyStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final available = status.isAvailable;
    final color = available
        ? scheme.primary
        : status.availability == DependencyAvailability.missing
        ? scheme.error
        : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            available
                ? Icons.check_circle_outline_rounded
                : status.availability == DependencyAvailability.missing
                ? Icons.error_outline_rounded
                : Icons.remove_circle_outline_rounded,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      status.displayName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        status.statusLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!status.required)
                      Text(
                        'Opcional',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                if (status.version != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    'Versión: ${status.version}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (status.detail != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    status.detail!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
