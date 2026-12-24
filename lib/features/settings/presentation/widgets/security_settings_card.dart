import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/integrity_verification_service.dart';
import '../../../../core/widgets/section_card.dart';

/// Sección `Ajustes > Seguridad` para verificar hashes SHA-256 y estado de firma.
class SecuritySettingsCard extends ConsumerStatefulWidget {
  const SecuritySettingsCard({super.key});

  @override
  ConsumerState<SecuritySettingsCard> createState() =>
      _SecuritySettingsCardState();
}

class _SecuritySettingsCardState extends ConsumerState<SecuritySettingsCard> {
  IntegrityReport? _report;
  bool _checking = false;

  Future<void> _runCheck() async {
    final service = ref.read(integrityServiceProvider);
    if (service == null) return;
    setState(() => _checking = true);
    final result = await service.verifyNow();
    if (!mounted) return;
    setState(() {
      _report = result;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final service = ref.watch(integrityServiceProvider);

    return SectionCard(
      title: 'Seguridad e integridad (SHA-256)',
      subtitle:
          'Comprueba el hash SHA-256 del ejecutable frente al manifiesto SHA256SUMS.txt y consulta el estado de firma.',
      leadingIcon: Icons.verified_user_outlined,
      child: service == null
          ? Text(
              'El servicio de verificación se activa al ejecutar la app completa.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Verificar integridad en cada inicio'),
                  subtitle: const Text(
                    'Por defecto se comprueba en el primer arranque; actívalo para validar siempre.',
                  ),
                  value: service.verifyOnEveryLaunch,
                  onChanged: (value) async {
                    await service.setVerifyOnEveryLaunch(value);
                    if (mounted) setState(() {});
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('verify-integrity-button'),
                    onPressed: _checking ? null : _runCheck,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: Text(
                      _checking ? 'Verificando…' : 'Verificar integridad ahora',
                    ),
                  ),
                ),
                if (_report != null) ...<Widget>[
                  const SizedBox(height: 14),
                  _IntegrityReportBox(report: _report!),
                ],
              ],
            ),
    );
  }
}

class _IntegrityReportBox extends StatelessWidget {
  const _IntegrityReportBox({required this.report});

  final IntegrityReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isError = report.status == IntegrityStatus.mismatch;
    final isOk = report.status == IntegrityStatus.matched;
    final bg = isError
        ? scheme.errorContainer
        : (isOk
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest.withValues(alpha: 0.5));
    final fg = isError
        ? scheme.onErrorContainer
        : (isOk ? scheme.onPrimaryContainer : scheme.onSurface);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            report.message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Firma: ${report.signatureStatus}',
            style: theme.textTheme.bodySmall?.copyWith(color: fg),
          ),
          if (report.computedSha256 != null) ...<Widget>[
            const SizedBox(height: 4),
            SelectableText(
              'SHA-256 calculado: ${report.computedSha256}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
                color: fg,
              ),
            ),
          ],
          if (report.expectedSha256 != null) ...<Widget>[
            const SizedBox(height: 2),
            SelectableText(
              'SHA-256 esperado:  ${report.expectedSha256}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
                color: fg,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
