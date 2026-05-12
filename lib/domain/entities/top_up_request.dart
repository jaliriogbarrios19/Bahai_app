import 'package:freezed_annotation/freezed_annotation.dart';

part 'top_up_request.freezed.dart';
part 'top_up_request.g.dart';

@freezed
class TopUpRequest with _$TopUpRequest {
  const factory TopUpRequest({
    String? id,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'amount_bs') required double amountBs,
    @JsonKey(name: 'amount_usd') required double amountUsd,
    @JsonKey(name: 'currency_used') @Default('Bs') String currencyUsed,
    @Default('bank_transfer') String method,
    // Bank transfer fields
    @JsonKey(name: 'bank_name') String? bankName,
    @JsonKey(name: 'reference_number') String? referenceNumber,
    // USDT fields
    @JsonKey(name: 'wallet_address') String? walletAddress,
    String? txid,
    String? network,
    // Status
    @Default('pending') String status,
    @JsonKey(name: 'reviewed_by') String? reviewedBy,
    @JsonKey(name: 'reviewed_at') DateTime? reviewedAt,
    @JsonKey(name: 'rejection_reason') String? rejectionReason,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
  }) = _TopUpRequest;

  factory TopUpRequest.fromJson(Map<String, dynamic> json) =>
      _$TopUpRequestFromJson(json);
}

@freezed
class ExchangeRate with _$ExchangeRate {
  const factory ExchangeRate({
    String? id,
    @JsonKey(name: 'rate_bs_per_usd') required double rateBsPerUsd,
    @JsonKey(name: 'set_by') required String setBy,
    @JsonKey(name: 'created_at') DateTime? createdAt,
  }) = _ExchangeRate;

  factory ExchangeRate.fromJson(Map<String, dynamic> json) =>
      _$ExchangeRateFromJson(json);
}
