import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/billing/top_up_repository.dart';

class TopUpScreen extends ConsumerStatefulWidget {
  const TopUpScreen({super.key});

  @override
  ConsumerState<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends ConsumerState<TopUpScreen> {
  final _amountController = TextEditingController();
  final _referenceController = TextEditingController();
  final _bankController = TextEditingController();
  final _walletController = TextEditingController();
  final _txidController = TextEditingController();
  String _method = 'bank_transfer';
  double _rate = 60.0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadRate();
  }

  Future<void> _loadRate() async {
    final repo = sl<TopUpRepository>();
    final rate = await repo.getExchangeRate();
    if (mounted) setState(() => _rate = rate);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _bankController.dispose();
    _walletController.dispose();
    _txidController.dispose();
    super.dispose();
  }

  double get _estimatedUsd {
    final bs = double.tryParse(_amountController.text) ?? 0;
    return bs / _rate;
  }

  Future<void> _submit() async {
    final bs = double.tryParse(_amountController.text);
    if (bs == null || bs <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un monto válido')));
      return;
    }

    setState(() => _submitting = true);
    try {
      final repo = sl<TopUpRepository>();
      await repo.submitRequest(
        amountBs: bs,
        amountUsd: _estimatedUsd,
        method: _method,
        bankName: _method == 'bank_transfer' ? _bankController.text.trim() : null,
        referenceNumber: _method == 'bank_transfer' ? _referenceController.text.trim() : null,
        walletAddress: _method == 'usdt_trc20' ? _walletController.text.trim() : null,
        txid: _method == 'usdt_trc20' ? _txidController.text.trim() : null,
        network: _method == 'usdt_trc20' ? 'TRC-20' : null,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Solicitud enviada. Será verificada en breve.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Recargar Saldo'),
      ),
      body: Form(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Método de pago', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'bank_transfer', label: Text('Transferencia'), icon: Icon(Icons.account_balance)),
                ButtonSegment(value: 'usdt_trc20', label: Text('USDT TRC-20'), icon: Icon(Icons.currency_bitcoin)),
              ],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            const SizedBox(height: 24),

            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Monto en Bs',
                prefixText: 'Bs. ',
                suffixText: _estimatedUsd > 0 ? '~ \$${_estimatedUsd.toStringAsFixed(2)}' : null,
                suffixStyle: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                helperText: 'Tasa: 1 USD = Bs. ${_rate.toStringAsFixed(2)}',
              ),
            ),
            const SizedBox(height: 24),

            if (_method == 'bank_transfer') ...[
              TextFormField(
                controller: _bankController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Banco', hintText: 'Ej: Banesco, Mercantil...'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _referenceController,
                decoration: const InputDecoration(
                  labelText: 'Número de referencia',
                  hintText: 'Nro. de comprobante de la transferencia',
                ),
              ),
              const SizedBox(height: 8),
              _InfoCard(
                title: 'Datos para la transferencia',
                content: 'Realiza la transferencia a la cuenta indicada por el administrador de tu agrupación.\n\n'
                    'Luego ingresa el número de referencia aquí.\n'
                    'Tu saldo se acreditará en un plazo de 24 horas.',
                theme: theme,
              ),
            ] else ...[
              TextFormField(
                controller: _walletController,
                decoration: const InputDecoration(
                  labelText: 'Tu wallet (TRC-20)',
                  hintText: 'Dirección de tu billetera USDT',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _txidController,
                decoration: const InputDecoration(
                  labelText: 'TXID de la transacción',
                  hintText: 'Hash de la transacción en la blockchain',
                ),
              ),
              const SizedBox(height: 8),
              _InfoCard(
                title: 'Datos para el envío USDT',
                content: 'Envía USDT (TRC-20) a la dirección proporcionada por el administrador.\n\n'
                    'Copia el TXID desde la blockchain (tronscan.org) y pégalo aquí.\n'
                    'Tu saldo se acreditará en un plazo de 24 horas.',
                theme: theme,
              ),
            ],
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Enviar Solicitud'),
            ),

            const SizedBox(height: 32),
            Text('Historial de recargas', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _RequestHistory(),
          ],
        ),
      ),
    );
  }
}

class _RequestHistory extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<dynamic>>(
      future: sl<TopUpRepository>().getMyHistory(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Text('Sin solicitudes', style: Theme.of(context).textTheme.bodySmall);
        }
        return Column(
          children: snapshot.data!.map((r) => ListTile(
            title: Text('Bs. ${((r as dynamic).amountBs as num).toStringAsFixed(2)} → \$${((r as dynamic).amountUsd as num).toStringAsFixed(2)}'),
            subtitle: Text('${(r as dynamic).method} · ${_statusLabel((r as dynamic).status as String)}'),
            trailing: Icon(_statusIcon((r as dynamic).status as String), size: 16, color: _statusColor((r as dynamic).status as String)),
            dense: true,
          )).toList(),
        );
      },
    );
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'approved': return 'Aprobada';
      case 'rejected': return 'Rechazada';
      default: return 'Pendiente';
    }
  }

  IconData _statusIcon(String s) {
    switch (s) {
      case 'approved': return Icons.check_circle;
      case 'rejected': return Icons.cancel;
      default: return Icons.hourglass_empty;
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'approved': return Colors.green;
      case 'rejected': return Colors.red;
      default: return Colors.orange;
    }
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String content;
  final ThemeData theme;
  const _InfoCard({required this.title, required this.content, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: theme.colorScheme.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.info_outline, size: 16, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(title, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
            ]),
            const SizedBox(height: 4),
            Text(content, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

