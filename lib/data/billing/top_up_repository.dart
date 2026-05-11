import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/top_up_request.dart';

class TopUpRepository {
  final SupabaseClient _supabase;
  final AppLogger _logger;

  TopUpRepository(this._supabase, this._logger);

  String? get _uid => _supabase.auth.currentUser?.id;

  Future<TopUpRequest> submitRequest({
    required double amountBs, required double amountUsd, required String method,
    String? bankName, String? referenceNumber,
    String? walletAddress, String? txid, String? network,
  }) async {
    final map = await _supabase.from('top_up_requests').insert({
      'user_id': _uid, 'amount_bs': amountBs, 'amount_usd': amountUsd,
      'method': method, 'bank_name': bankName, 'reference_number': referenceNumber,
      'wallet_address': walletAddress, 'txid': txid, 'network': network,
      'status': 'pending', 'created_at': DateTime.now().toIso8601String(),
    }).select().single();
    return TopUpRequest.fromJson(map!);
  }

  Future<List<TopUpRequest>> getMyHistory() async {
    final list = await _supabase.from('top_up_requests').select()
        .eq('user_id', _uid!).order('created_at', ascending: false).limit(20);
    return list.map((j) => TopUpRequest.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<List<TopUpRequest>> getPending() async {
    final list = await _supabase.from('top_up_requests').select()
        .eq('status', 'pending').order('created_at', ascending: true);
    return list.map((j) => TopUpRequest.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<void> approve(String requestId, String userId, double amountUsd) async {
    await _supabase.from('top_up_requests').update({
      'status': 'approved', 'reviewed_by': _uid, 'reviewed_at': DateTime.now().toIso8601String(),
    }).eq('id', requestId);

    final account = await _supabase.from('billing_accounts')
        .select('id, balance').eq('user_id', userId).single();

    if (account != null) {
      final accountId = account['id'] as String;
      final newBalance = (account['balance'] as num).toDouble() + amountUsd;

      await _supabase.from('billing_accounts').update({
        'balance': newBalance, 'last_topup_at': DateTime.now().toIso8601String(),
        'lifetime_topup': newBalance, 'status': 'active',
      }).eq('id', accountId);

      await _supabase.from('billing_transactions').insert({
        'account_id': accountId, 'type': 'topup', 'amount': amountUsd,
        'balance_after': newBalance, 'provider': 'manual',
        'description': 'Recarga aprobada (${requestId.substring(0, 8)})',
      });
    }
  }

  Future<void> reject(String requestId, String reason) async {
    await _supabase.from('top_up_requests').update({
      'status': 'rejected', 'reviewed_by': _uid,
      'reviewed_at': DateTime.now().toIso8601String(), 'rejection_reason': reason,
    }).eq('id', requestId);
  }

  Future<(double, String)> getBalance() async {
    final map = await _supabase.from('billing_accounts')
        .select('balance, status').eq('user_id', _uid!).single();
    if (map != null) {
      return ((map['balance'] as num).toDouble(), map['status'] as String? ?? 'active');
    }
    return (0.0, 'active');
  }

  Future<double> getExchangeRate() async {
    try {
      final map = await _supabase.from('exchange_rates')
          .select('rate_bs_per_usd').order('created_at', ascending: false).limit(1).maybeSingle();
      if (map != null) return (map['rate_bs_per_usd'] as num).toDouble();
    } catch (_) {}
    return 60.0;
  }

  Future<void> setExchangeRate(double rate) async {
    await _supabase.from('exchange_rates').insert({
      'rate_bs_per_usd': rate, 'set_by': _uid, 'created_at': DateTime.now().toIso8601String(),
    });
  }
}
