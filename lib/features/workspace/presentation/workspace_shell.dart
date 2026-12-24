import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/paypal_donate_dialog.dart';
import '../../about/presentation/about_page.dart';
import '../../hardware/presentation/hardware_page.dart';
import '../../media/domain/engines/media_engine_adapter.dart';
import '../../settings/presentation/settings_page.dart';
import './state/workspace_controller.dart';
import './workspace_page.dart';

/// Estructura adaptativa: barra lateral en escritorio/Web y pestañas en móvil.
class WorkspaceShell extends ConsumerStatefulWidget {
  const WorkspaceShell({super.key});

  @override
  ConsumerState<WorkspaceShell> createState() => _WorkspaceShellState();
}

class _WorkspaceShellState extends ConsumerState<WorkspaceShell> {
  int _selectedIndex = 0;

  static const List<_NavigationItem> _items = <_NavigationItem>[
    _NavigationItem(
      label: 'Trabajo',
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
    ),
    _NavigationItem(
      label: 'Hardware',
      icon: Icons.memory_outlined,
      selectedIcon: Icons.memory_rounded,
    ),
    _NavigationItem(
      label: 'Ajustes',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
    _NavigationItem(
      label: 'Acerca de',
      icon: Icons.info_outline_rounded,
      selectedIcon: Icons.info_rounded,
    ),
  ];

  void _select(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  Widget _buildPage(WorkspaceController controller) {
    return switch (_selectedIndex) {
      0 => WorkspacePage(
        controller: controller,
        onOpenHardware: () => _select(1),
        onOpenSettings: () => _select(2),
      ),
      1 => HardwarePage(controller: controller),
      2 => const SettingsPage(),
      _ => AboutPage(controller: controller),
    };
  }

  @override
  Widget build(BuildContext context) {
    // Observa el estado para reconstruir las páginas cuando cambia el
    // controlador; las acciones se delegan al notifier.
    ref.watch(workspaceControllerProvider);
    final controller = ref.read(workspaceControllerProvider.notifier);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    if (wide) {
      return Scaffold(
        floatingActionButton:
            _selectedIndex == 0 ? const PayPalDonateFab() : null,
        body: SafeArea(
          child: Row(
            children: <Widget>[
              _SideNavigation(
                selectedIndex: _selectedIndex,
                onSelected: _select,
                controller: controller,
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _buildPage(controller)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            const _AppLogo(size: 34),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Open Mux',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _BackendChip(controller: controller, compact: true),
          ),
        ],
      ),
      body: _buildPage(controller),
      floatingActionButton:
          _selectedIndex == 0 ? const PayPalDonateFab() : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _select,
        destinations: <Widget>[
          for (final item in _items)
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selectedIcon),
              label: item.label,
            ),
        ],
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selectedIndex,
    required this.onSelected,
    required this.controller,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final WorkspaceController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: 252,
      color: scheme.surface,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: <Widget>[
                const _AppLogo(size: 40),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Open Mux',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Multimedia open source',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          for (var index = 0;
              index < _WorkspaceShellState._items.length;
              index++) ...<Widget>[
            _SideNavItem(
              item: _WorkspaceShellState._items[index],
              selected: selectedIndex == index,
              onTap: () => onSelected(index),
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(),
          _BackendChip(controller: controller, compact: false),
          const SizedBox(height: 12),
          Text(
            'Licencia MIT · Open source\nSin anuncios, rastreo ni monetización.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavigationItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? item.selectedIcon : item.icon,
                size: 20,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Text(
                item.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppLogo extends StatelessWidget {
  const _AppLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        Icons.alt_route_rounded,
        color: scheme.onPrimary,
        size: size * 0.56,
      ),
    );
  }
}

class _BackendChip extends StatelessWidget {
  const _BackendChip({required this.controller, required this.compact});

  final WorkspaceController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = scheme.onSecondaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: <Widget>[
          Icon(
            _iconFor(controller),
            size: 17,
            color: foreground,
          ),
          const SizedBox(width: 7),
          if (compact)
            Text(
              controller.isEngineUnconfigured
                  ? 'Sin motor'
                  : controller.backendName,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Motor activo',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: foreground.withValues(alpha: 0.8),
                    ),
                  ),
                  Text(
                    controller.backendName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static IconData _iconFor(WorkspaceController controller) {
    return switch (controller.engineKind) {
      MediaEngineKind.local => Icons.computer_rounded,
      MediaEngineKind.cobalt => Icons.hub_outlined,
      MediaEngineKind.worker => Icons.cloud_done_outlined,
      MediaEngineKind.fallback => Icons.alt_route_rounded,
      MediaEngineKind.unconfigured => Icons.cloud_off_rounded,
    };
  }
}
