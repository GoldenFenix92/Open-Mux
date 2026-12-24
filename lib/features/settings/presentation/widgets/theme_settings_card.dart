import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_config_service.dart';
import '../../../../core/widgets/section_card.dart';

/// Tarjeta de configuración de temas: Light, Dark, variantes y Personalizado.
class ThemeSettingsCard extends ConsumerWidget {
  const ThemeSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final config = ref.watch(themeControllerProvider);
    final controller = ref.read(themeControllerProvider.notifier);

    return SectionCard(
      title: 'Apariencia y temas',
      subtitle:
          'Elige entre modo Claro, Oscuro, Automático o Personalizado con editor de colores y validación de contraste.',
      leadingIcon: Icons.palette_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SegmentedButton<AppThemeModeOption>(
            key: const ValueKey('theme-mode-selector'),
            segments: const <ButtonSegment<AppThemeModeOption>>[
              ButtonSegment<AppThemeModeOption>(
                value: AppThemeModeOption.system,
                label: Text('Sistema'),
              ),
              ButtonSegment<AppThemeModeOption>(
                value: AppThemeModeOption.light,
                label: Text('Light'),
              ),
              ButtonSegment<AppThemeModeOption>(
                value: AppThemeModeOption.dark,
                label: Text('Dark'),
              ),
              ButtonSegment<AppThemeModeOption>(
                value: AppThemeModeOption.custom,
                label: Text('Personalizado'),
              ),
            ],
            selected: <AppThemeModeOption>{config.mode},
            onSelectionChanged: (selection) =>
                controller.setMode(selection.first),
          ),
          const SizedBox(height: 16),
          if (config.mode == AppThemeModeOption.system ||
              config.mode == AppThemeModeOption.light) ...<Widget>[
            Text(
              'Variante Light',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final variant in ThemeVariant.lightVariants)
                  ChoiceChip(
                    key: ValueKey<String>('theme-light-${variant.name}'),
                    avatar: CircleAvatar(
                      backgroundColor: variant.seedColor,
                      radius: 8,
                    ),
                    label: Text(variant.label),
                    selected: config.lightVariant == variant,
                    onSelected: (_) => controller.setLightVariant(variant),
                  ),
              ],
            ),
          ],
          if (config.mode == AppThemeModeOption.system ||
              config.mode == AppThemeModeOption.dark) ...<Widget>[
            if (config.mode == AppThemeModeOption.system)
              const SizedBox(height: 14),
            Text(
              'Variante Dark',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final variant in ThemeVariant.darkVariants)
                  ChoiceChip(
                    key: ValueKey<String>('theme-dark-${variant.name}'),
                    avatar: CircleAvatar(
                      backgroundColor: variant.seedColor,
                      radius: 8,
                    ),
                    label: Text(variant.label),
                    selected: config.darkVariant == variant,
                    onSelected: (_) => controller.setDarkVariant(variant),
                  ),
              ],
            ),
          ],
          if (config.mode == AppThemeModeOption.custom) ...<Widget>[
            const Divider(height: 24),
            _CustomThemeEditor(
              colors: config.customColors,
              onChanged: controller.updateCustomColors,
              onRestore: () => controller.restoreCustomDefaults(),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'El logotipo de Open Mux se adapta automáticamente al tema activo.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomThemeEditor extends StatelessWidget {
  const _CustomThemeEditor({
    required this.colors,
    required this.onChanged,
    required this.onRestore,
  });

  final CustomThemeColors colors;
  final ValueChanged<CustomThemeColors> onChanged;
  final VoidCallback onRestore;

  Future<void> _pickColor(
    BuildContext context,
    String label,
    Color current,
    ValueChanged<Color> onPicked,
  ) async {
    final picked = await showDialog<Color>(
      context: context,
      builder: (_) => _ColorPickerDialog(title: label, initial: current),
    );
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgContrast = colors.textOnBackgroundContrast;
    final surfContrast = colors.textOnSurfaceContrast;
    final contrastOk = colors.hasAcceptableContrast;

    final entries = <({String label, Color color, ValueChanged<Color> apply})>[
      (
        label: 'Fondo principal',
        color: colors.background,
        apply: (c) => onChanged(colors.copyWith(background: c)),
      ),
      (
        label: 'Superficie / tarjetas',
        color: colors.surface,
        apply: (c) => onChanged(colors.copyWith(surface: c)),
      ),
      (
        label: 'Barra lateral',
        color: colors.sidebar,
        apply: (c) => onChanged(colors.copyWith(sidebar: c)),
      ),
      (
        label: 'Acento primario',
        color: colors.primary,
        apply: (c) => onChanged(colors.copyWith(primary: c)),
      ),
      (
        label: 'Texto principal',
        color: colors.textPrimary,
        apply: (c) => onChanged(colors.copyWith(textPrimary: c)),
      ),
      (
        label: 'Texto secundario',
        color: colors.textSecondary,
        apply: (c) => onChanged(colors.copyWith(textSecondary: c)),
      ),
      (
        label: 'Bordes',
        color: colors.border,
        apply: (c) => onChanged(colors.copyWith(border: c)),
      ),
      (
        label: 'Éxito',
        color: colors.success,
        apply: (c) => onChanged(colors.copyWith(success: c)),
      ),
      (
        label: 'Advertencia',
        color: colors.warning,
        apply: (c) => onChanged(colors.copyWith(warning: c)),
      ),
      (
        label: 'Error',
        color: colors.error,
        apply: (c) => onChanged(colors.copyWith(error: c)),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Editor de tema personalizado',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('restore-custom-theme-button'),
              onPressed: onRestore,
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const Text('Restaurar valores por defecto'),
            ),
          ],
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Base oscura (para iconos y controles del sistema)',
          ),
          value: colors.isDarkBase,
          onChanged: (value) => onChanged(colors.copyWith(isDarkBase: value)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in entries)
              ActionChip(
                avatar: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: entry.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border),
                  ),
                ),
                label: Text(entry.label),
                onPressed: () =>
                    _pickColor(context, entry.label, entry.color, entry.apply),
              ),
          ],
        ),
        const SizedBox(height: 14),
        // Vista previa en vivo
        Container(
          key: const ValueKey('custom-theme-live-preview'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 68,
                decoration: BoxDecoration(
                  color: colors.sidebar,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.menu_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Vista previa en vivo',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Texto secundario sobre tarjeta',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _StatusPill(label: 'Éxito', color: colors.success),
                          _StatusPill(label: 'Aviso', color: colors.warning),
                          _StatusPill(label: 'Error', color: colors.error),
                          _StatusPill(label: 'Acento', color: colors.primary),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Icon(
              contrastOk
                  ? Icons.check_circle_outline_rounded
                  : Icons.warning_amber_rounded,
              size: 18,
              color: contrastOk ? colors.success : colors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                contrastOk
                    ? 'Contraste WCAG correcto (fondo ${bgContrast.toStringAsFixed(1)}:1, tarjeta ${surfContrast.toStringAsFixed(1)}:1).'
                    : 'Contraste bajo (< 4.5:1): fondo ${bgContrast.toStringAsFixed(1)}:1, tarjeta ${surfContrast.toStringAsFixed(1)}:1. Ajusta el texto o el fondo.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: contrastOk ? colors.textSecondary : colors.warning,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final onColor = color.computeLuminance() > 0.45
        ? Colors.black
        : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.initial});

  final String title;
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  static const List<Color> _swatches = <Color>[
    Color(0xFF0F1419),
    Color(0xFF182028),
    Color(0xFF1E293B),
    Color(0xFFF8FAFC),
    Color(0xFFFFFFFF),
    Color(0xFFE2E8F0),
    Color(0xFF0F766E),
    Color(0xFF14B8A6),
    Color(0xFF1D4ED8),
    Color(0xFF60A5FA),
    Color(0xFFB45309),
    Color(0xFFF59E0B),
    Color(0xFF16A34A),
    Color(0xFF22C55E),
    Color(0xFFDC2626),
    Color(0xFFEF4444),
    Color(0xFF0F172A),
    Color(0xFF94A3B8),
  ];

  late Color _selected;
  late final TextEditingController _hexController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    _hexController = TextEditingController(text: _toHex(widget.initial));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  static String _toHex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _applyHex(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) {
      setState(() => _error = 'Usa formato #RRGGBB (6 dígitos hex).');
      return;
    }
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) {
      setState(() => _error = 'Valor hexadecimal inválido.');
      return;
    }
    setState(() {
      _error = null;
      _selected = Color(0xFF000000 | parsed);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Color: ${widget.title}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final swatch in _swatches)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      setState(() {
                        _selected = swatch;
                        _hexController.text = _toHex(swatch);
                        _error = null;
                      });
                    },
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: swatch,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _selected == swatch
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.withValues(alpha: 0.45),
                          width: _selected == swatch ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _hexController,
              decoration: InputDecoration(
                labelText: 'Código HEX',
                hintText: '#14B8A6',
                errorText: _error,
              ),
              onChanged: _applyHex,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _error == null
              ? () => Navigator.of(context).pop(_selected)
              : null,
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}
