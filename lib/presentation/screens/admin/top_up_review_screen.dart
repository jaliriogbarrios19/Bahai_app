import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/di/injection_container.dart';
import '../../../data/billing/top_up_repository.dart';
import '../../../domain/entities/top_up_request.dart';

class TopUpReviewScreen extends ConsumerStatefulWidget {
  const TopUpReviewScreen({super.key});

  @override
  ConsumerState<TopUpReviewScreen> createState() => _TopUpReviewScreenState();
}

class _TopUpReviewScreenState extends ConsumerState<TopUpReviewScreen> {
  List<TopUpRequest> _requests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = sl<TopUpRepository>();
      final pending = await repo.getPending();
      if (mounted) setState(() { _requests = pending; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(TopUpRequest req) async {
    if (req.id == null) return;
    try {
      final repo = sl<TopUpRepository>();
      await repo.approve(req.id!, req.userId, req.amountUsd);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Acreditado \$${req.amountUsd.toStringAsFixed(2)}')));
        _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _reject(TopUpRequest req) async {
    if (req.id == null) return;
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: TextFormField(
          controller: reasonController,
          decoration: const InputDecoration(hintText: 'Motivo del rechazo...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, reasonController.text),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    if (reason != null) {
      try {
        final repo = sl<TopUpRepository>();
        await repo.reject(req.id!, reason.isNotEmpty ? reason : 'Sin motivo');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Solicitud rechazada')));
          _load();
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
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
        title: const Text('Verificar Recargas'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _requests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, size: 64, color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                      const SizedBox(height: 16),
                      Text('Sin solicitudes pendientes', style: theme.textTheme.headlineMedium),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _requests.length,
                    itemBuilder: (context, index) {
                      final req = _requests[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(req.method == 'bank_transfer'
                                      ? Icons.account_balance
                                      : Icons.currency_bitcoin,
                                      size: 20, color: theme.colorScheme.primary),
                                  const SizedBox(width: 8),
                                  Text(
                                    req.method == 'bank_transfer' ? 'Transferencia' : 'USDT TRC-20',
                                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const Spacer(),
                                  Text('Bs. ${req.amountBs.toStringAsFixed(2)}',
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('Equivalente: \$${req.amountUsd.toStringAsFixed(2)}',
                                  style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 4),
                              if (req.method == 'bank_transfer') ...[
                                if (req.bankName != null) Text('Banco: ${req.bankName}'),
                                if (req.referenceNumber != null) Text('Ref: ${req.referenceNumber}'),
                              ] else ...[
                                if (req.walletAddress != null)
                                  Text('Wallet: ${req.walletAddress!.substring(0, min(24, req.walletAddress!.length))}...'),
                                if (req.txid != null)
                                  Text('TXID: ${req.txid!.substring(0, min(16, req.txid!.length))}...'),
                              ],
                              Text('Solicitado: ${_formatDate(req.createdAt)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5))),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.check, size: 18, color: Colors.green),
                                      label: const Text('Aprobar'),
                                      onPressed: () => _approve(req),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.close, size: 18, color: Colors.red),
                                      label: const Text('Rechazar'),
                                      onPressed: () => _reject(req),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  int min(int a, int b) => a < b ? a : b;

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

