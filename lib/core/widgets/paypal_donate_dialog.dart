import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Correo receptor de PayPal del proyecto.
const String kPayPalBusinessEmail = 'thelionblack92@gmail.com';

/// Construye la URL oficial de donación de PayPal para [amountUsd].
Uri buildPayPalDonateUri(double amountUsd) {
  final formatted = amountUsd == amountUsd.roundToDouble()
      ? amountUsd.toStringAsFixed(0)
      : amountUsd.toStringAsFixed(2);
  return Uri.https('www.paypal.com', '/donate/', <String, String>{
    'business': kPayPalBusinessEmail,
    'currency_code': 'USD',
    'amount': formatted,
    'item_name': 'Apoyo voluntario a Open Mux',
  });
}

/// Botón flotante para la esquina inferior derecha de la interfaz de descarga.
class PayPalDonateFab extends StatelessWidget {
  const PayPalDonateFab({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FloatingActionButton.extended(
      key: const ValueKey('paypal-donate-fab'),
      onPressed: () => PayPalDonateDialog.show(context),
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      icon: const Icon(Icons.volunteer_activism_rounded),
      label: const Text('Donar (PayPal)'),
      tooltip: 'Apoyar el desarrollo de Open Mux por PayPal',
    );
  }
}

/// Diálogo para elegir un monto ($1–$10 USD o personalizado) y abrir PayPal.
class PayPalDonateDialog extends StatefulWidget {
  const PayPalDonateDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const PayPalDonateDialog(),
    );
  }

  @override
  State<PayPalDonateDialog> createState() => _PayPalDonateDialogState();
}

class _PayPalDonateDialogState extends State<PayPalDonateDialog> {
  static const List<int> _presetAmounts = <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  int? _selectedPreset = 5;
  bool _useCustom = false;
  late final TextEditingController _customController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _customController = TextEditingController();
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  double? get _resolvedAmount {
    if (!_useCustom) return _selectedPreset?.toDouble();
    final raw = _customController.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) return null;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  String _formatAmount(double amount) {
    return amount == amount.roundToDouble()
        ? '\$${amount.toStringAsFixed(0)}'
        : '\$${amount.toStringAsFixed(2)}';
  }

  Future<void> _openPayPal() async {
    final amount = _resolvedAmount;
    if (amount == null) {
      setState(() {
        _error = 'Ingresa un monto válido mayor a \$0 USD.';
      });
      return;
    }
    setState(() => _error = null);
    final uri = buildPayPalDonateUri(amount);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (launched) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _error =
              'No se pudo abrir el navegador. Puedes copiar el correo o la URL de PayPal.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'No se pudo abrir PayPal automáticamente en este dispositivo.';
      });
    }
  }

  Future<void> _copyEmail() async {
    await Clipboard.setData(const ClipboardData(text: kPayPalBusinessEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Correo de PayPal copiado: $kPayPalBusinessEmail'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currentAmount = _resolvedAmount;

    return AlertDialog(
      title: const Row(
        children: <Widget>[
          Icon(Icons.volunteer_activism_rounded),
          SizedBox(width: 10),
          Expanded(child: Text('Apoyar con PayPal')),
        ],
      ),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Open Mux es software libre y gratuito. Si deseas apoyar su desarrollo, elige un monto en USD o escribe uno personalizado:',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final amount in _presetAmounts)
                    ChoiceChip(
                      key: ValueKey<String>('paypal-amount-$amount'),
                      label: Text('\$$amount'),
                      selected: !_useCustom && _selectedPreset == amount,
                      onSelected: (_) {
                        setState(() {
                          _useCustom = false;
                          _selectedPreset = amount;
                          _error = null;
                        });
                      },
                    ),
                  ChoiceChip(
                    key: const ValueKey('paypal-amount-custom'),
                    label: const Text('Personalizado'),
                    selected: _useCustom,
                    onSelected: (_) {
                      setState(() {
                        _useCustom = true;
                        _error = null;
                      });
                    },
                  ),
                ],
              ),
              if (_useCustom) ...<Widget>[
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('paypal-custom-amount-field'),
                  controller: _customController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() => _error = null),
                  decoration: const InputDecoration(
                    labelText: 'Monto personalizado (USD)',
                    hintText: 'Ej. 15 o 25.50',
                    prefixText: '\$ ',
                    suffixText: 'USD',
                  ),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Cuenta PayPal: $kPayPalBusinessEmail',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _copyEmail,
          child: const Text('Copiar correo'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
        FilledButton.icon(
          key: const ValueKey('paypal-open-button'),
          onPressed: _openPayPal,
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(
            currentAmount == null
                ? 'Abrir PayPal'
                : 'Abrir PayPal (${_formatAmount(currentAmount)} USD)',
          ),
        ),
      ],
    );
  }
}
